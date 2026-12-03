// Transport facade. Its public request surface is typed entirely on
// `lib/core/contracts/network_contracts.dart`, so a caller can hold an
// ApiClient without importing `package:dio`.
// ignore_for_file: directives_ordering

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_starter/core/config/app_config.dart';
import 'package:flutter_starter/core/contracts/network_contracts.dart';
import 'package:flutter_starter/core/constants/api_endpoints.dart';
import 'package:flutter_starter/core/errors/exceptions.dart';
import 'package:flutter_starter/core/logging/logging_service.dart';
import 'package:flutter_starter/core/network/adapters/dio_network_client.dart';
import 'package:flutter_starter/core/network/interceptors/api_logging_interceptor.dart';
import 'package:flutter_starter/core/network/interceptors/auth_interceptor.dart';
import 'package:flutter_starter/core/network/interceptors/cache_interceptor.dart';
import 'package:flutter_starter/core/network/interceptors/error_interceptor.dart';

import 'package:flutter_starter/core/network/interceptors/performance_interceptor.dart';
import 'package:flutter_starter/core/network/interceptors/retry_interceptor.dart';
import 'package:flutter_starter/core/network/ssl_pinning.dart';
import 'package:flutter_starter/core/network/unreadable_body_transformer.dart';
import 'package:flutter_starter/core/performance/i_performance_service.dart';
import 'package:flutter_starter/core/storage/secure_storage_service.dart';
import 'package:flutter_starter/core/storage/storage_service.dart';

/// API client for making HTTP requests
class ApiClient {
  /// Creates an instance of [ApiClient] with configured Dio instance
  ///
  /// [storageService] - Storage service for non-sensitive data
  /// [secureStorageService] - Secure storage service for authentication
  /// tokens
  /// [authInterceptor] - Auth interceptor for token management and refresh
  /// [loggingService] - Optional logging service; when set, adds
  /// [ApiLoggingInterceptor] for HTTP logging.
  /// [performanceService] - Optional performance service for automatic HTTP
  /// request tracking
  /// [sslPinning] - Certificate pinning policy; defaults to
  /// [SslPinning.fromConfig] (`ENABLE_SSL_PINNING` / `API_SSL_FINGERPRINTS`)
  /// [cacheConfig] - `CacheInterceptor` freshness policy; defaults to
  /// [CacheConfig]'s one hour fresh, seven days as a fallback
  /// [retryInitialDelay] and [retryMaxJitter] - Override
  /// [RetryInterceptor]'s backoff, so a test that walks the retry path does
  /// not sleep through it
  /// [releaseMode] lets host tests exercise the native release HTTPS guard.
  ApiClient({
    required StorageService storageService,
    required SecureStorageService secureStorageService,
    required AuthInterceptor authInterceptor,
    LoggingService? loggingService,
    IPerformanceService? performanceService,
    SslPinning? sslPinning,
    CacheConfig? cacheConfig,
    @visibleForTesting Duration? retryInitialDelay,
    @visibleForTesting Duration? retryMaxJitter,
    @visibleForTesting bool releaseMode = kReleaseMode,
  }) : this._fromDio(
         _createDio(
           storageService,
           secureStorageService,
           authInterceptor,
           loggingService,
           performanceService,
           sslPinning ?? SslPinning.fromConfig(),
           cacheConfig,
           retryInitialDelay,
           retryMaxJitter,
           releaseMode,
         ),
       );

  ApiClient._fromDio(Dio dio)
    : _dio = dio,
      _networkClient = DioNetworkClient(
        dio,
        deadline: Duration(seconds: AppConfig.apiTimeout),
      ),
      _responseCache = dio.interceptors.whereType<CacheInterceptor>().single;

  /// Creates the facade over an explicitly configured alternate transport.
  ///
  /// [networkClient] owns serialization, status validation, HTTPS/pinning,
  /// authentication/refresh, retry, deadlines and cancellation. It must
  /// preserve session isolation, including a logout during refresh.
  /// [responseCache] must clear the bodies that this transport actually caches;
  /// the existing auth repository resolves this same port for logout.
  /// This constructor does not install Dio or its interceptors.
  ApiClient.withTransport({
    required INetworkClient networkClient,
    required IHttpResponseCache responseCache,
  }) : _dio = null,
       _networkClient = networkClient,
       _responseCache = responseCache;

  static Dio _createDio(
    StorageService storageService,
    SecureStorageService secureStorageService,
    AuthInterceptor authInterceptor,
    LoggingService? loggingService,
    IPerformanceService? performanceService,
    SslPinning sslPinning,
    CacheConfig? cacheConfig,
    Duration? retryInitialDelay,
    Duration? retryMaxJitter,
    bool releaseMode,
  ) {
    final dio = Dio(
      BaseOptions(
        baseUrl: AppConfig.baseUrl + ApiEndpoints.apiVersion,
        connectTimeout: Duration(seconds: AppConfig.apiConnectTimeout),
        receiveTimeout: Duration(seconds: AppConfig.apiReceiveTimeout),
        sendTimeout: Duration(seconds: AppConfig.apiSendTimeout),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    // A JSON-typed body that does not parse is the server's answer, not a lost
    // connection. Only the transformer can tell it from a FormatException
    // raised before the request was sent; see UnreadableBodyTransformer.
    dio.transformer = UnreadableBodyTransformer(dio.transformer);

    // SSL Pinning Configuration.
    //
    // Native staging/production releases guard every redirect hop against
    // cleartext. Pinning remains independent of that scheme requirement;
    // requesting pins without fingerprints logs and asserts eagerly.
    final pinnedAdapter = sslPinning.createAdapter(
      requireHttps:
          releaseMode && (AppConfig.isStaging || AppConfig.isProduction),
    );
    if (pinnedAdapter != null) {
      dio.httpClientAdapter = pinnedAdapter;
    }

    // Let the 401 replay client borrow this transport, so a retry carrying a
    // freshly minted access token goes through the same pinned adapter
    // instead of a bare, system-trust-store Dio.
    authInterceptor.attachTransport(dio);

    // Shares AuthInterceptor's token store on purpose: the cache must know
    // whether a credential exists, and it cannot learn that from the request
    // headers, which AuthInterceptor only writes at its own position in the
    // chain. See CacheInterceptor's class doc.
    final cacheInterceptor = CacheInterceptor(
      storageService: storageService,
      tokenStore: authInterceptor.tokenStore,
      cacheConfig: cacheConfig,
    );

    // A forced logout (401 whose refresh fails) has to empty the same cache
    // `AuthRepositoryImpl.logout()` empties, or the session boundary the user
    // did not choose leaves cached bodies behind.
    authInterceptor.attachResponseCache(cacheInterceptor);

    // Add interceptors - Order matters!
    //
    // dio runs `onRequest` in list order AND `onError` in list order (see
    // `dio_mixin.dart`: both loops iterate `interceptors` forwards). An
    // `onError` that calls `handler.reject(...)` terminates the error chain,
    // so every interceptor registered after it never sees the error.
    // ErrorInterceptor does exactly that, therefore it must be registered
    // LAST - registering it first silently disabled retry, 401 token refresh,
    // performance trace teardown and error logging.
    //
    // CacheInterceptor should be early to intercept requests before network
    // AuthInterceptor handles token injection and 401 refresh
    // RetryInterceptor retries transient failures (timeouts, 5xx)
    // ApiLoggingInterceptor logs a redacted stand-in for the DioException
    // (omitted if loggingService is null)
    // PerformanceInterceptor sits after Auth and Retry so its trace records
    // how the request finally ended - a refreshed-and-replayed 401 is the
    // replay's 200, not a failed 401
    // (omitted if performanceService is null)
    // cacheInterceptor.staleFallback serves a stale cache entry when the
    // refetch failed for transport reasons. Its handler.resolve ends the
    // chain, so it comes after retry, logging and the trace stop
    // ErrorInterceptor converts whatever survives into a domain exception
    dio.interceptors.addAll([
      cacheInterceptor,
      authInterceptor,
      RetryInterceptor(
        dio: dio,
        loggingService: loggingService,
        initialExecutionDelay: retryInitialDelay ?? const Duration(seconds: 1),
        maxJitter: retryMaxJitter ?? const Duration(milliseconds: 500),
      ),
      if (loggingService != null)
        ApiLoggingInterceptor(loggingService: loggingService),
      if (performanceService != null)
        PerformanceInterceptor(performanceService: performanceService),
      cacheInterceptor.staleFallback,
      ErrorInterceptor(),
    ]);

    return dio;
  }

  final Dio? _dio;
  final INetworkClient _networkClient;
  final IHttpResponseCache _responseCache;

  /// Escape hatch onto the underlying Dio instance.
  ///
  /// Deliberately kept, and deliberately not on any request path. No verb on
  /// this class accepts or returns a dio type, so reaching for
  /// `.dio` is an explicit opt-out of [INetworkClient] rather than something
  /// an ordinary `post()` forces on the caller. Use it for transport-level
  /// concerns only - swapping [Dio.httpClientAdapter], inspecting
  /// [Dio.interceptors], reading [BaseOptions]. Typing a data source on what
  /// it returns puts `package:dio` back in the feature layer, which is the
  /// leak the typed verbs closed.
  /// Available on the default Dio constructor only. An injected transport has
  /// no Dio instance; accessing this getter then throws [UnsupportedError].
  Dio get dio =>
      _dio ??
      (throw UnsupportedError(
        'The injected transport has no Dio instance; use networkClient.',
      ));

  /// Getter for transport-agnostic network contract.
  INetworkClient get networkClient => _networkClient;

  /// The locally persisted HTTP response cache installed on this client.
  ///
  /// Session teardown calls `clearCache()` on it so cached bodies do not
  /// survive a logout.
  IHttpResponseCache get responseCache => _responseCache;

  /// GET request
  ///
  /// [path] - The endpoint path
  /// [queryParameters] - Optional query parameters
  /// [headers] - Optional per-request headers
  /// [cancellation] - Optional handle that cancels the request
  /// Returns a [Future] that completes with a [NetworkResponse]
  /// Throws domain exceptions (ServerException, NetworkException, etc.)
  Future<NetworkResponse<dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
    RequestCancellation? cancellation,
  }) async {
    return await _send(
      NetworkRequest(
        path: path,
        method: NetworkMethod.get,
        queryParameters: queryParameters ?? const <String, dynamic>{},
        headers: headers ?? const <String, String>{},
        cancellation: cancellation,
      ),
    );
  }

  /// POST request
  ///
  /// [path] - The endpoint path
  /// [data] - Optional request body data
  /// [queryParameters] - Optional query parameters
  /// [headers] - Optional per-request headers
  /// [cancellation] - Optional handle that cancels the request
  /// Returns a [Future] that completes with a [NetworkResponse]
  /// Throws domain exceptions (ServerException, NetworkException, etc.)
  Future<NetworkResponse<dynamic>> post(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
    RequestCancellation? cancellation,
  }) async {
    return await _send(
      NetworkRequest(
        path: path,
        method: NetworkMethod.post,
        body: data,
        queryParameters: queryParameters ?? const <String, dynamic>{},
        headers: headers ?? const <String, String>{},
        cancellation: cancellation,
      ),
    );
  }

  /// PUT request
  ///
  /// [path] - The endpoint path
  /// [data] - Optional request body data
  /// [queryParameters] - Optional query parameters
  /// [headers] - Optional per-request headers
  /// [cancellation] - Optional handle that cancels the request
  /// Returns a [Future] that completes with a [NetworkResponse]
  /// Throws domain exceptions (ServerException, NetworkException, etc.)
  Future<NetworkResponse<dynamic>> put(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
    RequestCancellation? cancellation,
  }) async {
    return await _send(
      NetworkRequest(
        path: path,
        method: NetworkMethod.put,
        body: data,
        queryParameters: queryParameters ?? const <String, dynamic>{},
        headers: headers ?? const <String, String>{},
        cancellation: cancellation,
      ),
    );
  }

  /// PATCH request
  ///
  /// [path] - The endpoint path
  /// [data] - Optional request body data
  /// [queryParameters] - Optional query parameters
  /// [headers] - Optional per-request headers
  /// [cancellation] - Optional handle that cancels the request
  /// Returns a [Future] that completes with a [NetworkResponse]
  /// Throws domain exceptions (ServerException, NetworkException, etc.)
  Future<NetworkResponse<dynamic>> patch(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
    RequestCancellation? cancellation,
  }) async {
    return await _send(
      NetworkRequest(
        path: path,
        method: NetworkMethod.patch,
        body: data,
        queryParameters: queryParameters ?? const <String, dynamic>{},
        headers: headers ?? const <String, String>{},
        cancellation: cancellation,
      ),
    );
  }

  /// DELETE request
  ///
  /// [path] - The endpoint path
  /// [data] - Optional request body data
  /// [queryParameters] - Optional query parameters
  /// [headers] - Optional per-request headers
  /// [cancellation] - Optional handle that cancels the request
  /// Returns a [Future] that completes with a [NetworkResponse]
  /// Throws domain exceptions (ServerException, NetworkException, etc.)
  Future<NetworkResponse<dynamic>> delete(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
    RequestCancellation? cancellation,
  }) async {
    return await _send(
      NetworkRequest(
        path: path,
        method: NetworkMethod.delete,
        body: data,
        queryParameters: queryParameters ?? const <String, dynamic>{},
        headers: headers ?? const <String, String>{},
        cancellation: cancellation,
      ),
    );
  }

  Future<NetworkResponse<dynamic>> _send(
    NetworkRequest request,
  ) async {
    try {
      return await _networkClient.send(request);
    } on AppException {
      rethrow;
    } on NetworkError catch (e) {
      throw NetworkException(e.toString(), code: e.code);
    } on Exception catch (e) {
      throw NetworkException(e.toString());
    }
  }
}
