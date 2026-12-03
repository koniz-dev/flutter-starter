import 'package:flutter/foundation.dart';
import 'package:flutter_starter/core/startup/startup_failure_app.dart';
import 'package:flutter_starter/core/storage/secure_storage_service.dart';

/// The error to show for a failed startup on [platform].
///
/// On macOS, the template ships the `keychain-access-groups` entitlement
/// commented out, because it needs a development certificate; an unsigned
/// build then fails its storage migration on every launch. Asked through
/// [keychainRefuses] (`SecureStorageService.keychainRefusesEntitlement`), that
/// case becomes a [StartupConfigurationError], which
/// the failure screen shows as a build problem with no retry - retrying and
/// reinstalling cannot fix it, signing the build does. Every other failure
/// is returned unchanged.
Future<Object> diagnoseStartupFailure(
  Object error, {
  required TargetPlatform platform,
  required Future<bool> Function() keychainRefuses,
}) async {
  if (kIsWeb || platform != TargetPlatform.macOS) return error;
  if (error is StartupConfigurationError) return error;
  if (!await keychainRefuses()) return error;
  return StartupConfigurationError(
    'This macOS build is not signed with the keychain-access-groups '
    'entitlement, so the secure Keychain refuses it '
    '(errSecMissingEntitlement, '
    '${SecureStorageService.errSecMissingEntitlement}). Set up macOS '
    'signing and uncomment that entitlement in '
    'macos/Runner/DebugProfile.entitlements and Release.entitlements, as '
    'docs/guides/onboarding/getting-started.md describes, then rebuild. '
    'Original error: $error',
  );
}
