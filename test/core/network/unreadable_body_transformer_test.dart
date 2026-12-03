@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter_starter/core/errors/dio_exception_mapper.dart';
import 'package:flutter_starter/core/errors/exceptions.dart';
import 'package:flutter_starter/core/network/interceptors/cache_interceptor.dart';
import 'package:flutter_starter/core/network/interceptors/error_interceptor.dart';
import 'package:flutter_starter/core/network/interceptors/retry_interceptor.dart';
import 'package:flutter_starter/core/network/unreadable_body_transformer.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/in_memory_stores.dart';

class _Adapter implements HttpClientAdapter {
  _Adapter(this.status, this.body, {this.then});
  final int status;
  final String body;

  /// Served from the second call on, when set.
  final (int, String)? then;
  int calls = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls++;
    final (replyStatus, replyBody) = calls > 1 && then != null
        ? then!
        : (status, body);
    return ResponseBody.fromBytes(
      utf8.encode(replyBody),
      replyStatus,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Future<Object> _failure(Dio dio, Future<Object?> Function(Dio) call) async {
  try {
    await call(dio);
  } on DioException catch (e) {
    return e.error!;
  }
  fail('the request did not fail');
}

Dio _dio(_Adapter adapter) {
  final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test'))
    ..httpClientAdapter = adapter
    ..interceptors.add(ErrorInterceptor());
  return dio..transformer = UnreadableBodyTransformer(dio.transformer);
}

void main() {
  for (final status in [200, 401, 503]) {
    test('a JSON-typed $status body that does not parse is an unreadable '
        'response, not a lost connection', () async {
      final error = await _failure(
        _dio(_Adapter(status, '<html>Bad Gateway</html>')),
        (dio) => dio.get<dynamic>('/x'),
      );

      expect(error, isA<ServerException>());
      expect(
        (error as ServerException).code,
        DioExceptionMapper.unreadableResponseCode,
      );
      // dio drops the response when decoding throws; the transformer still
      // reads the status, which decides whether a refresh ends the session.
      expect(error.statusCode, status);
    });
  }

  test('a valid body still decodes', () async {
    final response = await _dio(
      _Adapter(200, '{"ok":true}'),
    ).get<Map<String, dynamic>>('/x');

    expect(response.data, {'ok': true});
  });

  test('an invalid header value, raised before sending, is not blamed on the '
      'server', () async {
    final dio = Dio()..httpClientAdapter = IOHttpClientAdapter();
    dio.transformer = UnreadableBodyTransformer(dio.transformer);
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) => request.response.close());

    DioException? thrown;
    try {
      await dio.get<dynamic>(
        'http://127.0.0.1:${server.port}/x',
        options: Options(headers: {'X-Bad': 'a\nb'}),
      );
    } on DioException catch (e) {
      thrown = e;
    }

    // dart:io rejects the header before sending, with a FormatException in
    // the same shape as a decoding failure would have without the wrapper.
    expect(thrown?.error, isA<FormatException>());
    final mapped = DioExceptionMapper.map(thrown!);
    expect(mapped, isA<NetworkException>());
    expect(mapped.code, 'UNKNOWN_NETWORK_ERROR');
  });

  // A gateway's maintenance page sent as JSON arrives as `unknown` with no
  // response; its status lives only on the carried exception. Retry and the
  // stale-cache fallback decide by status, and skipped it.
  test('a 5xx unreadable body is retried like a readable 5xx', () async {
    final adapter = _Adapter(
      503,
      '<html>maintenance</html>',
      then: (200, '{}'),
    );
    final dio = _dio(adapter);
    dio.interceptors.insert(
      0,
      RetryInterceptor(
        dio: dio,
        initialExecutionDelay: Duration.zero,
        maxJitter: Duration.zero,
      ),
    );

    final response = await dio.get<dynamic>('/x');

    expect(response.statusCode, 200);
    expect(adapter.calls, 2);
  });

  test('a 4xx unreadable body is not retried', () async {
    final adapter = _Adapter(404, 'Not Found', then: (200, '{}'));
    final dio = _dio(adapter);
    dio.interceptors.insert(
      0,
      RetryInterceptor(
        dio: dio,
        initialExecutionDelay: Duration.zero,
        maxJitter: Duration.zero,
      ),
    );

    await _failure(dio, (dio) => dio.get<dynamic>('/x'));
    expect(adapter.calls, 1);
  });

  for (final (status, served) in [(503, true), (404, false)]) {
    test(
      'a $status unreadable body ${served ? 'falls back to' : 'does not '
                'fall back to'} the stale cache entry',
      () async {
        final cache = CacheInterceptor(storageService: InMemoryStorage());
        final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test'))
          ..httpClientAdapter = _Adapter(status, '<html>x</html>');
        dio
          ..transformer = UnreadableBodyTransformer(dio.transformer)
          ..interceptors.addAll([
            // Stands in for CacheInterceptor's request leg finding a stale
            // entry it may fall back to.
            InterceptorsWrapper(
              onRequest: (options, handler) {
                options.extra['http_cache_stale_fallback'] = Response<dynamic>(
                  requestOptions: options,
                  statusCode: 200,
                  data: {'stale': true},
                );
                handler.next(options);
              },
            ),
            cache.staleFallback,
          ]);

        if (served) {
          final response = await dio.get<dynamic>('/x');
          expect(response.data, {'stale': true});
        } else {
          await expectLater(
            dio.get<dynamic>('/x'),
            throwsA(isA<DioException>()),
          );
        }
      },
    );
  }

  test("unreadableStatus reads only the transformer's own exception", () {
    final options = RequestOptions(path: '/x');
    expect(
      UnreadableBodyTransformer.unreadableStatus(
        DioException(
          requestOptions: options,
          error: const ServerException(
            'x',
            code: DioExceptionMapper.unreadableResponseCode,
            statusCode: 503,
          ),
        ),
      ),
      503,
    );
    expect(
      UnreadableBodyTransformer.unreadableStatus(
        DioException(
          requestOptions: options,
          error: const ServerException('x', code: 'OTHER', statusCode: 503),
        ),
      ),
      isNull,
    );
  });
}
