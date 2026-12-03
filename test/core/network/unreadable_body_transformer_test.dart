@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter_starter/core/errors/dio_exception_mapper.dart';
import 'package:flutter_starter/core/errors/exceptions.dart';
import 'package:flutter_starter/core/network/interceptors/error_interceptor.dart';
import 'package:flutter_starter/core/network/unreadable_body_transformer.dart';
import 'package:flutter_test/flutter_test.dart';

class _Adapter implements HttpClientAdapter {
  _Adapter(this.status, this.body);
  final int status;
  final String body;
  int calls = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls++;
    return ResponseBody.fromBytes(
      utf8.encode(body),
      status,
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
}
