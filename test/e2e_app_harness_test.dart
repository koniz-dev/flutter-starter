import 'dart:async';
import 'dart:convert';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter/core/constants/ui_keys.dart';
import 'package:flutter_starter/features/auth/data/models/auth_response_model.dart';
import 'package:flutter_starter/features/auth/data/models/user_model.dart';
import 'package:flutter_starter/features/auth/di/auth_providers.dart';
import 'package:flutter_starter/features/auth/presentation/providers/auth_provider.dart';
import 'package:flutter_starter/main.dart' as app;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:patrol/patrol.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../integration_test/helpers/app_harness.dart';
import '../integration_test/helpers/auth_actions.dart';
import 'helpers/mock_factories.dart';

const _secureChannel = MethodChannel(
  'plugins.it_nomads.com/flutter_secure_storage',
);
const _preferencesChannel = MethodChannel(
  'plugins.flutter.io/shared_preferences',
);

class _MockPlatformAutomator extends Mock implements PlatformAutomator {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('fresh E2E boot reloads persisted session and logout', (
    tester,
  ) async {
    final preferences = <String, Object>{};
    final remote = MockAuthRemoteDataSource();
    when(() => remote.login(any(), any())).thenAnswer(
      (_) async => const AuthResponseModel(
        user: UserModel(id: 'native-user', email: 'test@example.com'),
        token: 'fixture-access',
        refreshToken: 'fixture-refresh',
      ),
    );
    when(
      () => remote.logout(
        accessToken: any(named: 'accessToken'),
        refreshToken: any(named: 'refreshToken'),
      ),
    ).thenAnswer((_) async {});
    final secure = <String, String>{};
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          ..setMockMethodCallHandler(_preferencesChannel, (call) async {
            final args = call.arguments as Map<Object?, Object?>?;
            final key = args?['key'] as String? ?? '';
            if (call.method.startsWith('getAll')) {
              return Map<String, Object>.from(preferences);
            }
            if (call.method.startsWith('set')) {
              preferences[key] = args!['value']!;
              return true;
            }
            if (call.method == 'remove') {
              preferences.remove(key);
              return true;
            }
            if (call.method == 'clear') {
              preferences.clear();
              return true;
            }
            throw MissingPluginException(call.method);
          })
          ..setMockMethodCallHandler(_secureChannel, (call) async {
            final args = call.arguments as Map<Object?, Object?>?;
            final key = args?['key'] as String? ?? '';
            switch (call.method) {
              case 'read':
                return secure[key];
              case 'write':
                secure[key] = args?['value'] as String? ?? '';
                return null;
              case 'delete':
                secure.remove(key);
                return null;
              case 'deleteAll':
                secure.clear();
                return null;
              default:
                return null;
            }
          })
          ..setMockMessageHandler('flutter/assets', (message) async {
            if (utf8.decode(message!.buffer.asUint8List()) != '.env') {
              return null;
            }
            return ByteData.sublistView(
              Uint8List.fromList(utf8.encode('ENVIRONMENT=development\n')),
            );
          });
    rootBundle.evict('.env');
    final originalFlutterError = FlutterError.onError;
    final originalPlatformError = PlatformDispatcher.instance.onError;
    final created = <ProviderContainer>[];
    final harness = AppHarness(
      createContainer: () {
        final container = app.createAppContainer(
          overrides: [authRemoteDataSourceProvider.overrideWithValue(remote)],
        );
        created.add(container);
        return container;
      },
    );
    addTearDown(() async {
      await harness.stop(tester);
      messenger
        ..setMockMethodCallHandler(_preferencesChannel, null)
        ..setMockMethodCallHandler(_secureChannel, null)
        ..setMockMessageHandler('flutter/assets', null);
      rootBundle.evict('.env');
    });

    await harness.boot(tester);
    await tester.pumpAndSettle();
    expect(find.byKey(UiKeys.loginSubmit), findsOneWidget);
    expect(FlutterError.onError, same(originalFlutterError));
    expect(PlatformDispatcher.instance.onError, same(originalPlatformError));

    final first = harness.container;
    await tester.runAsync(
      () => first
          .read(authNotifierProvider.notifier)
          .login('test@example.com', 'password123'),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(UiKeys.homeContent), findsOneWidget);

    final cachedPreferences = (await tester.runAsync(
      SharedPreferences.getInstance,
    ))!;
    expect(cachedPreferences.getString('boot_probe'), isNull);
    // A native-side change is invisible to the legacy preferences cache
    // until restart reloads it. This fails if reload() is removed.
    preferences['flutter.boot_probe'] = 'native-side update';
    await harness.restart(tester);
    await tester.pumpAndSettle();
    expect(created, hasLength(2));
    expect(harness.container, isNot(same(first)));
    expect(() => first.read(authNotifierProvider), throwsStateError);
    expect(find.byKey(UiKeys.homeContent), findsOneWidget);
    expect(harness.container.read(authNotifierProvider).user, isNotNull);
    expect(cachedPreferences.getString('boot_probe'), 'native-side update');

    final nativeLogout = Completer<void>();
    when(
      () => remote.logout(
        accessToken: any(named: 'accessToken'),
        refreshToken: any(named: 'refreshToken'),
      ),
    ).thenAnswer((_) => nativeLogout.future);
    var sawPendingLogout = false;
    var observingLogout = true;
    void releaseAfterPendingFrame(Duration _) {
      if (!observingLogout) return;
      final buttons = find.byKey(UiKeys.loginSubmit).evaluate();
      if (buttons.isNotEmpty &&
          (buttons.single.widget as ElevatedButton).onPressed == null) {
        sawPendingLogout = true;
        // Leave one complete login frame with native cleanup still pending.
        tester.binding.addPostFrameCallback((_) {
          if (!nativeLogout.isCompleted) nativeLogout.complete();
        });
      } else {
        tester.binding.addPostFrameCallback(releaseAfterPendingFrame);
      }
    }

    tester.binding.addPostFrameCallback(releaseAfterPendingFrame);
    try {
      await signOut(
        PatrolIntegrationTester(
          tester: tester,
          config: nativeFinderConfig,
          platformAutomator: _MockPlatformAutomator(),
        ),
      );
      expect(sawPendingLogout, isTrue);
      expect(nativeLogout.isCompleted, isTrue);
      expect(harness.container.read(authNotifierProvider).isLoading, isFalse);
    } finally {
      observingLogout = false;
      if (!nativeLogout.isCompleted) nativeLogout.complete();
    }
    await tester.pumpAndSettle();
    await harness.restart(tester);
    await tester.pumpAndSettle();
    expect(created, hasLength(3));
    expect(find.byKey(UiKeys.loginSubmit), findsOneWidget);
    expect(harness.container.read(authNotifierProvider).user, isNull);
    // A runner can replace its callbacks before addTearDown executes. Stopping
    // an already booted app must not reinstall obsolete callbacks over them.
    void nextFlutterHandler(FlutterErrorDetails details) {}
    bool nextPlatformHandler(Object error, StackTrace stack) => false;
    FlutterError.onError = nextFlutterHandler;
    PlatformDispatcher.instance.onError = nextPlatformHandler;
    try {
      await harness.stop(tester);
      expect(FlutterError.onError, same(nextFlutterHandler));
      expect(PlatformDispatcher.instance.onError, same(nextPlatformHandler));
    } finally {
      FlutterError.onError = originalFlutterError;
      PlatformDispatcher.instance.onError = originalPlatformError;
    }
  });
}
