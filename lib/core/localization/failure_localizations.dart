import 'package:flutter_starter/core/errors/failures.dart';
import 'package:flutter_starter/l10n/app_localizations.dart';

/// Failure codes the app itself sets and [FailureLocalizations] renders.
///
/// Feature code tags a [Failure] with one of these instead of repeating the
/// string, so the tag and the message it selects cannot drift apart.
abstract final class FailureCodes {
  /// Sign-in or registration was rejected because the email and password do
  /// not match an account - not an expired session, which plain
  /// [AuthFailure] means.
  static const String invalidCredentials = 'INVALID_CREDENTIALS';
}

/// The text a screen shows for a [Failure], in the user's language.
///
/// [Failure.message] is built for logs, not people: `DioExceptionMapper`
/// writes it in English and often appends dio's own wording ("This indicates
/// an error which most likely cannot be solved by the library"), and a
/// `ServerFailure` carries whatever the backend sent. Rendering it bypassed
/// the ARB pipeline, so a Vietnamese or Arabic user saw English transport
/// text.
///
/// This never returns [Failure.message]. HTTP client-error statuses select
/// rejection or throttling text first, then stable [Failure.code] values the
/// app itself produces, the [Failure] subtype, and a generic message.
/// Codes a backend invents are deliberately not
/// mapped here: add an entry when your API documents one.
///
/// ```dart
/// Text(failure.localizedMessage(context.l10n))
/// ```
extension FailureLocalizations on Failure {
  /// This failure's user-facing message in the language of [l10n].
  String localizedMessage(AppLocalizations l10n) {
    // Retain ServerFailure's transport/domain contract for retry and refresh,
    // but never let a backend code disguise rejection/throttling as an outage.
    if (this case ServerFailure(:final statusCode)) {
      if (statusCode == 429) return l10n.failureRateLimited;
      if (statusCode != null && statusCode >= 400 && statusCode < 500) {
        return l10n.failureRequestRejected;
      }
    }
    switch (code) {
      case FailureCodes.invalidCredentials:
        return l10n.failureInvalidCredentials;
      case 'CONNECTION_TIMEOUT':
      case 'SEND_TIMEOUT':
      case 'RECEIVE_TIMEOUT':
      case 'TRANSFORM_TIMEOUT':
        return l10n.failureTimeout;
      case 'CONNECTION_ERROR':
      case 'NETWORK_ERROR':
      case 'UNKNOWN_NETWORK_ERROR':
        return l10n.failureNoConnection;
      case 'BAD_CERTIFICATE':
        return l10n.failureInsecureConnection;
      case 'REQUEST_CANCELLED':
        return l10n.failureCancelled;
      case 'INVALID_AUTH_RESPONSE':
      // DioExceptionMapper.unreadableResponseCode: a JSON-typed body that
      // does not parse.
      case 'UNREADABLE_RESPONSE':
        return l10n.failureUnreadableResponse;
    }
    return switch (this) {
      NetworkFailure() => l10n.failureNoConnection,
      AuthFailure() => l10n.failureAuth,
      PermissionFailure() => l10n.failurePermission,
      NotFoundFailure() => l10n.failureNotFound,
      ValidationFailure() => l10n.failureValidation,
      CacheFailure() => l10n.failureStorage,
      ServerFailure() => l10n.failureServer,
      _ => l10n.failureUnknown,
    };
  }
}
