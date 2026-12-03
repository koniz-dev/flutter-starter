// An unsigned macOS build cannot use the data-protection Keychain, so its
// storage migration fails on every launch. SecureStorageService swallows the
// Keychain's reason (errSecMissingEntitlement, -34018) into `false`/`null`,
// so the failure screen showed "Local data could not be prepared ... Try
// again ... reinstalling", none of which helps. Startup now asks the
// Keychain once more and names the missing entitlement.

import 'package:flutter/services.dart';
import 'package:flutter_starter/core/startup/keychain_entitlement_diagnosis.dart';
import 'package:flutter_starter/core/startup/startup_failure_app.dart';
import 'package:flutter_starter/core/storage/migration/migration_executor.dart';
import 'package:flutter_starter/core/storage/secure_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';

const MethodChannel _secureChannel = MethodChannel(
  'plugins.it_nomads.com/flutter_secure_storage',
);

/// The exception flutter_secure_storage_darwin raises for -34018.
final PlatformException _missingEntitlement = PlatformException(
  code: 'Unexpected security result code',
  message: "Code: -34018, Message: A required entitlement isn't present.",
  details: -34018,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final migrationFailure = MigrationExecutionException(
    'Migration from v1 to v2 failed',
  );

  group('diagnoseStartupFailure', () {
    test('on macOS, a Keychain that refuses the build becomes a '
        'configuration error naming the entitlement', () async {
      final error = await diagnoseStartupFailure(
        migrationFailure,
        platform: TargetPlatform.macOS,
        keychainRefuses: () async => true,
      );

      expect(error, isA<StartupConfigurationError>());
      final message = (error as StartupConfigurationError).message;
      expect(message, contains('keychain-access-groups'));
      expect(message, contains('docs/guides/onboarding/getting-started'));
      expect(message, contains('$migrationFailure'));
    });

    test('on macOS, a Keychain that answers leaves the error alone', () async {
      final error = await diagnoseStartupFailure(
        migrationFailure,
        platform: TargetPlatform.macOS,
        keychainRefuses: () async => false,
      );

      expect(error, same(migrationFailure));
    });

    for (final platform in [
      TargetPlatform.iOS,
      TargetPlatform.android,
      TargetPlatform.windows,
    ]) {
      test('on $platform the Keychain is not asked', () async {
        var asked = false;
        final error = await diagnoseStartupFailure(
          migrationFailure,
          platform: platform,
          keychainRefuses: () async => asked = true,
        );

        expect(error, same(migrationFailure));
        expect(asked, isFalse);
      });
    }

    test('a configuration error is kept as it is', () async {
      final configuration = StartupConfigurationError('BASE_URL is not https');
      final error = await diagnoseStartupFailure(
        configuration,
        platform: TargetPlatform.macOS,
        keychainRefuses: () async => true,
      );

      expect(error, same(configuration));
    });
  });

  group('SecureStorageService.keychainRefusesEntitlement', () {
    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_secureChannel, null);
    });

    void answer(Future<Object?> Function() reply) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_secureChannel, (_) => reply());
    }

    test('is true for errSecMissingEntitlement', () async {
      answer(() async => throw _missingEntitlement);

      expect(await SecureStorageService().keychainRefusesEntitlement(), isTrue);
    });

    test('is false when the Keychain answers', () async {
      answer(() async => false);

      expect(
        await SecureStorageService().keychainRefusesEntitlement(),
        isFalse,
      );
    });

    test('is false for another Keychain error', () async {
      answer(
        () async => throw PlatformException(
          code: 'Unexpected security result code',
          message: 'Code: -25308, Message: User interaction is not allowed.',
          details: -25308,
        ),
      );

      expect(
        await SecureStorageService().keychainRefusesEntitlement(),
        isFalse,
      );
    });

    test('is false when the Keychain does not answer in time', () async {
      answer(() => Future<Object?>.delayed(const Duration(seconds: 5)));

      expect(
        await SecureStorageService().keychainRefusesEntitlement(
          timeout: const Duration(milliseconds: 50),
        ),
        isFalse,
      );
    });
  });
}
