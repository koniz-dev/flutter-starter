import 'package:dio/dio.dart';
import 'package:flutter_starter/core/errors/dio_exception_mapper.dart';
import 'package:flutter_starter/core/errors/exceptions.dart';

/// Reports a response body that does not decode as the server's answer, not
/// as a lost connection.
///
/// dio decodes a JSON-typed body inside its [Transformer], before it checks
/// the status, and a [FormatException] there drops the response: it reaches
/// `ErrorInterceptor` as an `unknown` [DioException] carrying only the
/// [FormatException], with no response and no status. A [FormatException]
/// raised before anything was sent - an invalid header value, a malformed
/// URL, an interceptor's own parse - arrives in exactly the same shape. This
/// wrapper tells the two apart by rethrowing a decoding failure as a
/// [ServerException] with [DioExceptionMapper.unreadableResponseCode] and the
/// response's real status, which the mapper passes through unchanged.
///
/// The status then decides as it does for a readable body: `AuthInterceptor`
/// refreshes on a 401, and a refresh that fails this way ends or keeps the
/// session by the refresh table in `docs/api/core/network.md` (a dead-token
/// 400/401/403 and an unreadable 2xx end it; a 5xx, 408 or 429 keeps it).
class UnreadableBodyTransformer extends Transformer {
  /// Wraps [inner], dio's default transformer unless the caller set another.
  UnreadableBodyTransformer(this.inner);

  /// The transformer that does the actual encoding and decoding.
  final Transformer inner;

  /// The HTTP status of [error] when it is an unreadable body this
  /// transformer reported, else null.
  ///
  /// dio drops the response when decoding throws, so `error.response` is
  /// null; the status survives only on the carried [ServerException]. Code
  /// that decides by status - retry, stale-cache fallback, 401 refresh -
  /// reads it here so a mislabeled 503 is treated as a 503.
  static int? unreadableStatus(DioException error) {
    final carried = error.error;
    if (error.response != null ||
        carried is! ServerException ||
        carried.code != DioExceptionMapper.unreadableResponseCode) {
      return null;
    }
    return carried.statusCode;
  }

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
        statusCode: responseBody.statusCode,
      );
    }
  }
}
