// Lightweight boundary contract file; repetitive per-member docs are omitted.
// ignore_for_file: public_member_api_docs

import 'dart:async';

/// Supported HTTP methods for transport-agnostic requests.
enum NetworkMethod { get, post, put, patch, delete }

/// Generic network request contract.
class NetworkRequest {
  const NetworkRequest({
    required this.path,
    required this.method,
    this.body,
    this.headers = const <String, String>{},
    this.queryParameters = const <String, dynamic>{},
    this.timeout,
    this.cancellation,
  });

  final String path;
  final NetworkMethod method;
  final dynamic body;
  final Map<String, String> headers;
  final Map<String, dynamic> queryParameters;
  final Duration? timeout;

  /// The transport must observe this signal and stop the underlying work.
  final RequestCancellation? cancellation;
}

/// Generic network response contract.
class NetworkResponse<T> {
  const NetworkResponse({
    required this.statusCode,
    required this.data,
    this.headers = const <String, List<String>>{},
  });

  final int statusCode;
  final T data;
  final Map<String, List<String>> headers;
}

/// Normalized network error contract at the transport boundary.
class NetworkError implements Exception {
  const NetworkError({
    required this.message,
    this.code,
    this.statusCode,
    this.cause,
  });

  final String message;
  final String? code;
  final int? statusCode;
  final Object? cause;

  /// Carries the message, code and status, so wrapping this in another
  /// exception never degrades to `Instance of 'NetworkError'`.
  @override
  String toString() {
    final details = <String>[
      if (code != null) 'code: $code',
      if (statusCode != null) 'statusCode: $statusCode',
    ];
    final label = details.isEmpty
        ? 'NetworkError'
        : 'NetworkError(${details.join(', ')})';
    return '$label: $message';
  }
}

/// Transport-agnostic network client contract.
///
/// Implementations resolve endpoint paths, encode bodies and reject
/// unsuccessful HTTP statuses before returning. They must honor
/// [NetworkRequest.cancellation]. Application-specific authentication, retry,
/// TLS and cache policies belong to the configured implementation.
abstract class INetworkClient {
  Future<NetworkResponse<dynamic>> send(NetworkRequest request);
}

/// Locally persisted HTTP response cache, as seen from outside the transport.
///
/// Exists so session teardown can drop cached response bodies without the auth
/// layer importing `ApiClient` or any dio type.
abstract class IHttpResponseCache {
  Future<void> clearCache();
}

/// A transport-agnostic signal for cancelling one or several requests.
///
/// Pass it on [NetworkRequest] (or an ApiClient verb). Implementations must
/// stop the underlying operation as well as any retry or refresh replay.
/// The default Dio adapter reports a NetworkException with code
/// `REQUEST_CANCELLED`. Alternate transports must preserve that cancellation
/// contract. Cancelling repeatedly does not change the first reason.
class RequestCancellation {
  final Completer<String?> _cancelled = Completer<String?>();

  /// Whether [cancel] has been called.
  bool get isCancelled => _cancelled.isCompleted;

  /// Completes with the reason given to [cancel], once it is called.
  Future<String?> get whenCancelled => _cancelled.future;

  /// Cancels every request this handle was passed to.
  void cancel([String? reason]) {
    if (!_cancelled.isCompleted) _cancelled.complete(reason);
  }
}
