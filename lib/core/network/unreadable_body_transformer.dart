import 'package:dio/dio.dart';
import 'package:flutter_starter/core/errors/dio_exception_mapper.dart';
import 'package:flutter_starter/core/errors/exceptions.dart';

/// Reports a response body that does not decode as the server's answer, not
/// as a lost connection.
///
/// dio decodes a JSON-typed body inside its [Transformer], before it checks
/// the status, and a [FormatException] there drops the response: it reaches
/// `ErrorInterceptor` as an `unknown` [DioException] carrying only the
/// [FormatException]. A [FormatException] raised before anything was sent -
/// an invalid header value, a malformed URL, an interceptor's own parse -
/// arrives in exactly the same shape. This wrapper tells the two apart by
/// rethrowing a decoding failure as a [ServerException] with
/// [DioExceptionMapper.unreadableResponseCode], which the mapper passes
/// through unchanged.
///
/// The status is unknown at that point, so the exception carries none: a 503
/// maintenance page sent as `application/json` looks the same as a garbage
/// 200. `AuthInterceptor` therefore keeps the session when the refresh
/// endpoint answers this way, as it does for a 5xx.
class UnreadableBodyTransformer extends Transformer {
  /// Wraps [inner], dio's default transformer unless the caller set another.
  UnreadableBodyTransformer(this.inner);

  /// The transformer that does the actual encoding and decoding.
  final Transformer inner;

  @override
  Future<String> transformRequest(RequestOptions options) =>
      inner.transformRequest(options);

  @override
  Future<dynamic> transformResponse(
    RequestOptions options,
    ResponseBody responseBody,
  ) async {
    try {
      return await inner.transformResponse(options, responseBody);
    } on FormatException catch (e) {
      throw ServerException(
        'Unreadable response: ${e.message}',
        code: DioExceptionMapper.unreadableResponseCode,
      );
    }
  }
}
