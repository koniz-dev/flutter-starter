@TestOn('vm')
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter/core/constants/app_constants.dart';
import 'package:flutter_starter/core/contracts/network_contracts.dart';
import 'package:flutter_starter/core/di/providers.dart';
import 'package:flutter_starter/core/errors/exception_to_failure_mapper.dart';
import 'package:flutter_starter/core/errors/exceptions.dart';
import 'package:flutter_starter/core/errors/failures.dart';
import 'package:flutter_starter/core/localization/failure_localizations.dart';
import 'package:flutter_starter/core/network/api_client.dart';
import 'package:flutter_starter/core/network/interceptors/auth_interceptor.dart';
import 'package:flutter_starter/core/session/session_providers.dart';
import 'package:flutter_starter/core/utils/result.dart';
import 'package:flutter_starter/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:flutter_starter/features/auth/di/auth_providers.dart';
import 'package:flutter_starter/features/auth/domain/auth_error_codes.dart';
import 'package:flutter_starter/features/auth/presentation/providers/auth_provider.dart';
import 'package:flutter_starter/l10n/app_localizations.dart';
import 'package:flutter_starter/main.dart' as app;
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/in_memory_stores.dart';

const _user = <String, Object>{
  'id': 'fixture-user',
  'email': 'fixture@example.test',
  'name': 'HTTP fixture user',
  'avatar_url': 'https://assets.example.test/avatar.png',
};

class _Reply {
  const _Reply(this.status, {this.body, this.raw});
  final int status;
  final Object? body;
  final String? raw;
}

_Reply _credentials({
  String access = 'access-v1',
  String refresh = 'refresh-v1',
}) => _Reply(
  200,
  body: {'user': _user, 'token': access, 'refresh_token': refresh},
);

class _WireRequest {
  _WireRequest(this.method, this.uri, this.headers, this.body);
  final String method;
  final Uri uri;
  final Map<String, String> headers;
  final Object? body;
}

/// Real sockets; Dio, the feature data sources and interceptors stay intact.
class _AuthServer {
  _AuthServer._(this._server) {
    respond = defaultReply;
    _server.listen(
      (request) {
        final pending = _serve(request);
        _pending.add(pending);
        unawaited(pending.whenComplete(() => _pending.remove(pending)));
      },
      onError: (Object error) {
        if (!_closing) errors.add(error);
      },
    );
  }

  static Future<_AuthServer> start() async =>
      _AuthServer._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));

  final HttpServer _server;
  final requests = <_WireRequest>[];
  final errors = <Object>[];
  final _pending = <Future<void>>{};
  final _barriers = <Completer<void>>[];
  bool _closing = false;
  String acceptedAccess = 'access-v1';
  late FutureOr<_Reply> Function(_WireRequest request) respond;

  Uri get origin => Uri(
    scheme: 'http',
    host: InternetAddress.loopbackIPv4.address,
    port: _server.port,
  );
  List<_WireRequest> at(String path) =>
      requests.where((r) => r.uri.path == '/v1$path').toList();

  Completer<void> barrier() {
    final result = Completer<void>();
    _barriers.add(result);
    return result;
  }

  _Reply defaultReply(_WireRequest request) {
    switch (request.uri.path) {
      case '/v1/public':
        return const _Reply(200, body: {'public': 'cached fixture body'});
      case '/v1/auth/login':
        return _credentials();
      case '/v1/auth/refresh':
        acceptedAccess = 'access-v2';
        return _credentials(access: 'access-v2', refresh: 'refresh-v2');
      case '/v1/auth/logout':
        return const _Reply(204);
      case '/v1/protected':
        if (request.headers['authorization'] != 'Bearer $acceptedAccess') {
          return const _Reply(401, body: {'message': 'access token expired'});
        }
        return _Reply(
          200,
          body: {
            'private': 'fixture body',
            'slot': request.uri.queryParameters['slot'],
          },
        );
      default:
        return const _Reply(404, body: {'message': 'unexpected fixture route'});
    }
  }

  Future<void> _serve(HttpRequest request) async {
    try {
      final text = await utf8.decoder.bind(request).join();
      final headers = <String, String>{};
      request.headers.forEach((key, values) {
        headers[key.toLowerCase()] = values.join(',');
      });
      final wire = _WireRequest(
        request.method,
        request.uri,
        headers,
        text.isEmpty ? null : jsonDecode(text),
      );
      requests.add(wire);
      final reply = await respond(wire);
      if (_closing) return;
      request.response
        ..statusCode = reply.status
        ..headers.contentType = ContentType.json;
      if (reply.raw != null) {
        request.response.write(reply.raw);
      } else if (reply.body != null) {
        request.response.write(jsonEncode(reply.body));
      }
    } on Object catch (error) {
      if (!_closing) {
        errors.add(error);
        request.response.statusCode = 500;
      }
    } finally {
      try {
        await request.response.close();
      } on Object catch (error) {
        if (!_closing) errors.add(error);
      }
    }
  }

  void beginClosing() {
    _closing = true;
    for (final barrier in _barriers) {
      if (!barrier.isCompleted) barrier.complete();
    }
  }

  Future<void> close() async {
    beginClosing();
    await _server.close(force: true);
    await Future.wait(_pending.toList());
  }
}

/// Listen immediately while a barrier holds the response, avoiding an unhandled
/// early error if an assertion fails before the barrier can be released.
Future<Object> _outcome(Future<Object> request) async {
  try {
    return await request;
  } on Object catch (error) {
    return error;
  }
}

/// The concurrent case observes the production single-flight guard.
/// Calling super first starts refresh or queues the error synchronously.
/// The barrier observes client handling of both real HTTP401 responses.
class _QueueObservedAuthInterceptor extends AuthInterceptor {
  _QueueObservedAuthInterceptor({
    required super.tokenStore,
    required super.refreshToken,
    required super.keyValueStore,
    required super.sessionSink,
    required super.sessionGeneration,
  });

  final twoHandled = Completer<void>();
  int _handled = 0;

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) {
    final pending = super.onError(err, handler);
    if (err.response?.statusCode == 401 &&
        err.requestOptions.path == '/protected' &&
        ++_handled == 2) {
      twoHandled.complete();
    }
    return pending;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _AuthServer server;
  late ProviderContainer container;
  late ApiClient api;
  late InMemoryStorage storage;
  late InMemoryTokenStore tokens;
  late void Function() observeQueue;
  late _QueueObservedAuthInterceptor queueObserver;

  setUp(() async {
    final previousHttpOverride = HttpOverrides.current;
    // Flutter's widget binding normally returns HTTP400 for every request.
    HttpOverrides.global = null;
    addTearDown(() => HttpOverrides.global = previousHttpOverride);
    server = await _AuthServer.start();
    ProviderContainer? ownedContainer;
    ApiClient? ownedApi;
    addTearDown(() async {
      server.beginClosing();
      try {
        ownedApi?.dio.close(force: true);
        ownedContainer?.dispose();
      } finally {
        await server.close();
      }
      expect(server.errors, isEmpty);
    });
    storage = InMemoryStorage()..values[AppConstants.themeKey] = 'dark';
    tokens = InMemoryTokenStore();
    void wire({bool countQueuedErrors = false}) {
      ownedApi?.dio.close(force: true);
      ownedContainer?.dispose();
      container = app.createAppContainer(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          tokenStoreProvider.overrideWithValue(tokens),
          if (countQueuedErrors)
            authInterceptorProvider.overrideWith((ref) {
              final interceptor = _QueueObservedAuthInterceptor(
                tokenStore: ref.watch(tokenStoreProvider),
                refreshToken: () => ref.read(tokenRefresherProvider)(),
                keyValueStore: ref.watch(keyValueStoreProvider),
                sessionSink: ref.read(sessionTerminationSinkProvider),
                sessionGeneration: ref.watch(sessionGenerationProvider),
              );
              queueObserver = interceptor;
              ref.onDispose(interceptor.dispose);
              return interceptor;
            }),
        ],
      );
      ownedContainer = container;
      api = container.read(apiClientProvider);
      ownedApi = api;
      final fixture = server.origin;
      // Preserve the path assembled by production, so a missing API version
      // cannot be concealed by the fixture's own destination configuration.
      api.dio.options.baseUrl = Uri.parse(api.dio.options.baseUrl)
          .replace(
            scheme: fixture.scheme,
            host: fixture.host,
            port: fixture.port,
          )
          .toString();
      expect(container.read(networkClientProvider), same(api));
      expect(
        container.read(authRemoteDataSourceProvider),
        isA<AuthRemoteDataSourceImpl>(),
      );
    }

    wire();
    observeQueue = () => wire(countQueuedErrors: true);
  });

  Future<void> login() async {
    await container
        .read(authNotifierProvider.notifier)
        .login('fixture@example.test', 'fixture-password');
    expect(container.read(authNotifierProvider).failure, isNull);
    expect(container.read(authNotifierProvider).user?.id, 'fixture-user');
  }

  void expectSignedOut() {
    expect(tokens.accessToken, isNull);
    expect(tokens.refreshToken, isNull);
    expect(storage.values, {AppConstants.themeKey: 'dark'});
    expect(container.read(authNotifierProvider).user, isNull);
    expect(container.read(authNotifierProvider).isLoading, isFalse);
  }

  Map<String, Object?> cacheValues() =>
      Map<String, Object?>.from(storage.values)
        ..remove(AppConstants.themeKey)
        ..remove(AppConstants.userDataKey);

  test(
    'HTTP login, protected request, refresh/replay and logout wire contract',
    () async {
      await api.get('/public');
      await api.get('/public');
      expect(server.at('/public'), hasLength(1));
      final publicCache = cacheValues();
      expect(publicCache, isNotEmpty);
      await login();
      final user = container.read(authNotifierProvider).user!;
      expect(user.email, _user['email']);
      expect(user.name, _user['name']);
      expect(user.avatarUrl, _user['avatar_url']);
      expect(tokens.accessToken, 'access-v1');
      expect(tokens.refreshToken, 'refresh-v1');
      expect(
        jsonDecode(storage.values[AppConstants.userDataKey]! as String),
        containsPair('avatar_url', _user['avatar_url']),
      );
      final loginRequest = server.at('/auth/login').single;
      expect(loginRequest.method, 'POST');
      expect(loginRequest.body, {
        'email': 'fixture@example.test',
        'password': 'fixture-password',
      });
      expect(
        loginRequest.headers['content-type'],
        startsWith('application/json'),
      );
      expect(loginRequest.headers['accept'], 'application/json');
      expect(loginRequest.headers['authorization'], isNull);
      expect((await api.get('/protected')).statusCode, 200);
      tokens.accessToken = 'expired-access';
      expect((await api.get('/protected')).statusCode, 200);
      expect(tokens.accessToken, 'access-v2');
      expect(tokens.refreshToken, 'refresh-v2');
      expect(server.at('/protected').map((r) => r.headers['authorization']), [
        'Bearer access-v1',
        'Bearer expired-access',
        'Bearer access-v2',
      ]);
      final refresh = server.at('/auth/refresh').single;
      expect(refresh.body, {'refresh_token': 'refresh-v1'});
      // Auth endpoints exclude recursive refresh, not bearer injection.
      expect(refresh.headers['authorization'], 'Bearer expired-access');
      expect(cacheValues(), publicCache);
      var locallyClearedBeforeRevocation = false;
      server.respond = (request) {
        if (request.uri.path == '/v1/auth/logout') {
          locallyClearedBeforeRevocation =
              tokens.accessToken == null &&
              tokens.refreshToken == null &&
              storage.values.length == 1;
        }
        return server.defaultReply(request);
      };
      await container.read(authNotifierProvider.notifier).logout();
      expect(locallyClearedBeforeRevocation, isTrue);
      expectSignedOut();
      expect(
        await container.read(authRepositoryProvider).isAuthenticated(),
        const Success(false),
      );
      final logout = server.at('/auth/logout').single;
      expect(logout.body, {'refresh_token': 'refresh-v2'});
      expect(logout.headers['authorization'], 'Bearer access-v2');
      expect(server.requests.map((r) => '${r.method} ${r.uri.path}'), [
        'GET /v1/public',
        'POST /v1/auth/login',
        'GET /v1/protected',
        'GET /v1/protected',
        'POST /v1/auth/refresh',
        'GET /v1/protected',
        'POST /v1/auth/logout',
      ]);
    },
  );

  test(
    'concurrent HTTP401 requests share one refresh and both replay',
    () async {
      observeQueue();
      await login();
      tokens.accessToken = 'expired-access';
      final refreshStarted = server.barrier();
      final releaseRefresh = server.barrier();
      server.respond = (request) async {
        if (request.uri.path == '/v1/auth/refresh') {
          if (!refreshStarted.isCompleted) refreshStarted.complete();
          await releaseRefresh.future;
        }
        return server.defaultReply(request);
      };
      final pending = Future.wait([
        _outcome(api.get('/protected', queryParameters: {'slot': 'a'})),
        _outcome(api.get('/protected', queryParameters: {'slot': 'b'})),
      ]);
      await queueObserver.twoHandled.future.timeout(const Duration(seconds: 5));
      await refreshStarted.future.timeout(const Duration(seconds: 5));
      expect(server.at('/auth/refresh'), hasLength(1));
      releaseRefresh.complete();
      final results = await pending;
      expect(results, everyElement(isA<NetworkResponse<dynamic>>()));
      expect(
        results.cast<NetworkResponse<dynamic>>().map((r) => r.statusCode),
        [200, 200],
      );
      expect(
        results.cast<NetworkResponse<dynamic>>().map(
          (r) => (r.data as Map<String, dynamic>)['slot'],
        ),
        ['a', 'b'],
      );
      expect(server.at('/auth/refresh'), hasLength(1));
      expect(server.at('/protected'), hasLength(4));
      expect(tokens.accessToken, 'access-v2');
      expect(container.read(authNotifierProvider).user, isNotNull);
    },
  );

  test(
    'logout during HTTP refresh cannot revive or replay the ended session',
    () async {
      await login();
      tokens.accessToken = 'expired-access';
      final refreshStarted = server.barrier();
      final releaseRefresh = server.barrier();
      server.respond = (request) async {
        if (request.uri.path == '/v1/auth/refresh') {
          refreshStarted.complete();
          await releaseRefresh.future;
        }
        return server.defaultReply(request);
      };
      final protected = _outcome(api.get('/protected'));
      await refreshStarted.future.timeout(const Duration(seconds: 5));
      // Join the existing operation to observe its late completion on the wire.
      final refresh = container.read(authRepositoryProvider).refreshToken();
      await container.read(authNotifierProvider.notifier).logout();
      expectSignedOut();
      releaseRefresh.complete();
      expect(
        (await refresh).failureOrNull?.code,
        AuthErrorCodes.sessionTerminated,
      );
      expect(
        await protected,
        isA<ServerException>().having((e) => e.statusCode, 'status', 401),
      );
      expect(server.at('/auth/refresh'), hasLength(1));
      expect(server.at('/protected'), hasLength(1));
      expectSignedOut();
      final restored = await container
          .read(authRepositoryProvider)
          .getCurrentUser();
      expect(restored.isSuccess, isTrue);
      expect(restored.dataOrNull, isNull);
    },
  );

  for (final rejection in <String, (_Reply, Type, String)>{
    'rejected credentials': (
      const _Reply(401, body: {'message': 'wrong credentials'}),
      AuthFailure,
      FailureCodes.invalidCredentials,
    ),
    'malformed auth fields': (
      const _Reply(
        200,
        body: {
          'user': {'id': 7, 'email': 'fixture@example.test'},
          'token': 'unusable-access',
        },
      ),
      ServerFailure,
      'INVALID_AUTH_RESPONSE',
    ),
    'malformed JSON': (
      const _Reply(200, raw: '{not-json'),
      ServerFailure,
      'UNREADABLE_RESPONSE',
    ),
    'unreadable rejected credentials': (
      const _Reply(401, raw: 'Unauthorized'),
      AuthFailure,
      FailureCodes.invalidCredentials,
    ),
  }.entries) {
    test(
      'HTTP login ${rejection.key} fails without storing credentials',
      () async {
        server.respond = (request) => request.uri.path == '/v1/auth/login'
            ? rejection.value.$1
            : server.defaultReply(request);
        await container
            .read(authNotifierProvider.notifier)
            .login('fixture@example.test', 'fixture-password');
        final failure = container.read(authNotifierProvider).failure!;
        expect(failure.runtimeType, rejection.value.$2);
        expect(failure.code, rejection.value.$3);
        // The server answered: a body it could not parse is not a lost
        // connection.
        expect(
          failure.localizedMessage(lookupAppLocalizations(const Locale('en'))),
          isNot(lookupAppLocalizations(const Locale('en')).failureNoConnection),
        );
        expectSignedOut();
        expect(server.at('/auth/login'), hasLength(1));
        expect(server.at('/auth/refresh'), isEmpty);
      },
    );
  }

  for (final rejection in <String, _Reply>{
    'rejected refresh': const _Reply(401, body: {'error': 'invalid_grant'}),
    'malformed refresh': const _Reply(200, body: {'token': 'unusable-access'}),
    // A JSON-typed body that does not parse: the status still decides.
    'unreadable 400 refresh': const _Reply(400, raw: 'Bad Request'),
    'unreadable 401 refresh': const _Reply(401, raw: 'Unauthorized'),
    'unreadable 403 refresh': const _Reply(403, raw: 'Forbidden'),
    'unreadable 200 refresh': const _Reply(200, raw: '<html>x</html>'),
  }.entries) {
    test(
      'HTTP ${rejection.key} terminates the session and clears cached bodies',
      () async {
        await api.get('/public');
        await login();
        tokens.accessToken = 'expired-access';
        server.respond = (request) => request.uri.path == '/v1/auth/refresh'
            ? rejection.value
            : server.defaultReply(request);
        expect(
          await _outcome(api.get('/protected')),
          isA<ServerException>().having((e) => e.statusCode, 'status', 401),
        );
        expectSignedOut();
        expect(server.at('/auth/refresh'), hasLength(1));
        expect(server.at('/protected'), hasLength(1));
        expect(server.at('/auth/logout'), isEmpty);
      },
    );
  }
  test(
    'HTTP 503 refresh whose JSON body does not parse keeps the session and '
    'fails the request as unreadable, not offline',
    () async {
      await login();
      tokens.accessToken = 'expired-access';
      server.respond = (request) => request.uri.path == '/v1/auth/refresh'
          ? const _Reply(503, raw: '<html>Bad Gateway</html>')
          : server.defaultReply(request);
      final outcome = await _outcome(api.get('/protected'));
      expect(outcome, isA<ServerException>(), reason: '$outcome');
      final failure = ExceptionToFailureMapper.map(outcome as ServerException);
      expect(failure, isA<ServerFailure>());
      expect(failure.code, 'UNREADABLE_RESPONSE');
      final en = lookupAppLocalizations(const Locale('en'));
      expect(failure.localizedMessage(en), en.failureUnreadableResponse);
      expect(outcome.statusCode, 503);
      // A 5xx is transport trouble, readable or not: the session survives.
      expect(tokens.accessToken, 'expired-access');
      expect(tokens.refreshToken, 'refresh-v1');
      expect(container.read(authNotifierProvider).user?.id, 'fixture-user');
      expect(server.at('/auth/refresh'), hasLength(1));
      expect(server.at('/protected'), hasLength(1));
    },
  );
  test(
    'HTTP replay after a refresh reports a non-JSON body as unreadable',
    () async {
      await login();
      tokens.accessToken = 'expired-access';
      var protectedCalls = 0;
      server.respond = (request) {
        if (request.uri.path == '/v1/protected' && ++protectedCalls == 2) {
          return const _Reply(200, raw: '<html>x</html>');
        }
        return server.defaultReply(request);
      };
      final outcome = await _outcome(api.get('/protected'));
      expect(
        outcome,
        isA<ServerException>().having(
          (e) => e.code,
          'code',
          'UNREADABLE_RESPONSE',
        ),
      );
      expect(server.at('/auth/refresh'), hasLength(1));
      expect(server.at('/protected'), hasLength(2));
    },
  );
  test(
    'HTTP 401 whose JSON body does not parse still refreshes and replays',
    () async {
      await login();
      tokens.accessToken = 'expired-access';
      server.respond = (request) =>
          request.uri.path == '/v1/protected' &&
              request.headers['authorization'] != 'Bearer access-v2'
          ? const _Reply(401, raw: 'Unauthorized')
          : server.defaultReply(request);
      final response = await api.get('/protected');
      expect(response.statusCode, 200);
      expect(server.at('/auth/refresh'), hasLength(1));
      expect(server.at('/protected'), hasLength(2));
      expect(tokens.accessToken, 'access-v2');
    },
  );

  test(
    'HTTP replay rejected with an unreadable 401 ends the session',
    () async {
      await login();
      tokens.accessToken = 'expired-access';
      server.respond = (request) => request.uri.path == '/v1/protected'
          ? const _Reply(401, raw: 'Unauthorized')
          : server.defaultReply(request);
      await _outcome(api.get('/protected'));
      expect(server.at('/auth/refresh'), hasLength(1));
      expect(server.at('/protected'), hasLength(2));
      expectSignedOut();
    },
  );
}
