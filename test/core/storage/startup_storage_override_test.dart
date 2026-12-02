import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter/core/contracts/network_contracts.dart';
import 'package:flutter_starter/core/di/providers.dart';
import 'package:flutter_starter/core/localization/localization_providers.dart';
import 'package:flutter_starter/core/logging/logging_providers.dart';
import 'package:flutter_starter/core/logging/logging_service.dart';
import 'package:flutter_starter/core/network/api_client.dart';
import 'package:flutter_starter/core/startup/startup_failure_app.dart';
import 'package:flutter_starter/core/storage/migration/migration_executor.dart';
import 'package:flutter_starter/core/storage/storage_migration_service.dart';
import 'package:flutter_starter/core/storage/storage_service.dart';
import 'package:flutter_starter/core/storage/storage_version.dart';
import 'package:flutter_starter/features/auth/presentation/screens/login_screen.dart';
import 'package:flutter_starter/main.dart' as app;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/in_memory_stores.dart';

/// Implements the contracts, not either native service.
class _Store extends InMemoryKeyValueStore
    implements IStorageService, IStrictStringRead {
  _Store(this.name, this.events);

  final String name;
  final List<String> events;
  bool initialized = false;
  final initializationStarted = Completer<void>();
  Future<void>? initializationBarrier;
  bool failInitialization = false;
  bool failStrictRead = false;
  String? rejectWrite;

  Future<void> initialize() async {
    events.add('$name:init');
    if (!initializationStarted.isCompleted) initializationStarted.complete();
    if (failInitialization) throw StateError('$name unavailable');
    final barrier = initializationBarrier;
    if (barrier != null) await barrier;
    initialized = true;
  }

  void _record(String operation, String key) {
    if (!initialized) throw StateError('$name used before initialization');
    events.add('$name:$operation:$key');
  }

  @override
  Future<String?> getString(String key) async {
    _record('read', key);
    // Optional feature reads may hide an unavailable vault. Migrations must
    // retain the strict capability instead of wrapping this store away.
    if (failStrictRead) return null;
    return await super.getString(key);
  }

  @override
  Future<String?> getStringOrThrow(String key) async {
    _record('strict', key);
    if (failStrictRead) throw StateError('$name read unavailable');
    return await super.getString(key);
  }

  @override
  Future<bool> setString(String key, String value) async {
    _record('write', key);
    if (rejectWrite == key) return false;
    return await super.setString(key, value);
  }

  @override
  Future<bool> remove(String key) async {
    _record('remove', key);
    return await super.remove(key);
  }
}

class _UnusedTransport implements INetworkClient, IHttpResponseCache {
  @override
  Future<NetworkResponse<dynamic>> send(NetworkRequest request) async =>
      throw StateError('Signed-out startup must not call the remote API');

  @override
  Future<void> clearCache() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<String> events;
  late _Store regular;
  late _Store secure;
  late List<ProviderContainer> containers;
  late Set<ProviderContainer> disposedContainers;

  ProviderContainer createContainer() {
    final transport = _UnusedTransport();
    late final ProviderContainer container;
    container = app.createAppContainer(
      overrides: [
        storageServiceProvider.overrideWith(
          (_) => throw StateError('Default preferences must not be resolved'),
        ),
        secureStorageServiceProvider.overrideWith(
          (_) => throw StateError('Default vault must not be resolved'),
        ),
        keyValueStoreProvider.overrideWithValue(regular),
        tokenStoreProvider.overrideWithValue(InMemoryTokenStore()),
        loggingServiceProvider.overrideWithValue(
          LoggingService(enableLogging: false),
        ),
        apiClientProvider.overrideWithValue(
          ApiClient.withTransport(
            networkClient: transport,
            responseCache: transport,
          ),
        ),
        storageMigrationServiceProvider.overrideWith((ref) {
          ref.onDispose(() => disposedContainers.add(container));
          return StorageMigrationService.withStores(
            storageService: regular,
            secureStorageService: secure,
            loggingService: ref.read(loggingServiceProvider),
            initializeRegularStorage: regular.initialize,
            initializeSecureStorage: secure.initialize,
          );
        }),
      ],
    );
    containers.add(container);
    return container;
  }

  setUp(() {
    events = [];
    regular = _Store('regular', events);
    secure = _Store('secure', events);
    containers = [];
    disposedContainers = {};
  });

  tearDown(() {
    for (final container in containers) {
      if (!disposedContainers.contains(container)) container.dispose();
    }
  });

  test(
    'startup migrates both alternate stores in order after initialization',
    () async {
      regular.values.addAll({'user_name': 'regular-user', 'theme': 'dark'});
      secure.values['user_name'] = 'secure-user';
      final container = createContainer();

      await container.read(storageInitializationProvider.future);

      for (final store in [regular, secure]) {
        expect(
          store.values[StorageVersion.versionKey],
          '${StorageVersion.current}',
        );
        expect(store.values.containsKey('user_name'), isFalse);
        expect(store.values['username'], '${store.name}-user');
        expect(
          events,
          contains('${store.name}:strict:${StorageVersion.versionKey}'),
        );
        expect(
          events.indexOf('${store.name}:init'),
          lessThan(
            events.indexOf('${store.name}:strict:${StorageVersion.versionKey}'),
          ),
        );
      }
      expect(regular.values['theme_mode'], 'dark');
      expect(
        events.indexOf('regular:write:${StorageVersion.versionKey}'),
        lessThan(events.indexOf('secure:init')),
      );
      expect(events.where((event) => event == 'regular:init'), hasLength(1));
    },
  );

  for (final secureFirst in [false, true]) {
    test('migration waits for asynchronous initialization '
        '(secure: $secureFirst)', () async {
      final store = secureFirst ? secure : regular;
      final release = Completer<void>();
      store.initializationBarrier = release.future;
      final pending = createContainer().read(
        storageInitializationProvider.future,
      );

      await store.initializationStarted.future;
      expect(store.initialized, isFalse);
      expect(
        events,
        isNot(contains('${store.name}:strict:${StorageVersion.versionKey}')),
      );
      release.complete();
      await pending;
      expect(
        store.values[StorageVersion.versionKey],
        '${StorageVersion.current}',
      );
    });
  }

  test('a rejected replacement write preserves the migration source', () async {
    regular.values['user_name'] = 'keep-me';
    regular.rejectWrite = 'username';
    final container = createContainer();

    await expectLater(
      container.read(storageInitializationProvider.future),
      throwsA(isA<MigrationExecutionException>()),
    );

    expect(regular.values['user_name'], 'keep-me');
    expect(regular.values['username'], isNull);
    expect(
      regular.values[StorageVersion.versionKey],
      '${StorageVersion.initial}',
    );
    expect(events, isNot(contains('secure:init')));
  });

  test(
    'a hidden secure read failure does not stamp or rewrite its data',
    () async {
      secure.failStrictRead = true;
      secure.values.addAll({
        StorageVersion.versionKey: '${StorageVersion.current}',
        'user_name': 'keep-secure-data',
      });
      final before = Map<String, Object?>.of(secure.values);

      await expectLater(
        createContainer().read(storageInitializationProvider.future),
        throwsA(isA<MigrationExecutionException>()),
      );

      expect(secure.values, before);
      expect(events, contains('secure:strict:${StorageVersion.versionKey}'));
      expect(
        events.where((event) => event.startsWith('secure:write:')),
        isEmpty,
      );
    },
  );

  for (final secureOnly in [false, true]) {
    test('single-store migration initializes only its own backend '
        '(secure: $secureOnly)', () async {
      final service = StorageMigrationService.withStores(
        storageService: regular,
        secureStorageService: secure,
        loggingService: LoggingService(enableLogging: false),
        initializeRegularStorage: regular.initialize,
        initializeSecureStorage: secure.initialize,
      );

      final version = secureOnly
          ? await service.migrateSecure()
          : await service.migrateRegular();

      expect(version, StorageVersion.current);
      expect(secureOnly ? secure.initialized : regular.initialized, isTrue);
      expect(secureOnly ? regular.initialized : secure.initialized, isFalse);
    });
  }

  group('real bootstrap with replacement storage', () {
    void installEnvironment() {
      rootBundle.evict('.env');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMessageHandler('flutter/assets', (message) async {
            if (utf8.decode(message!.buffer.asUint8List()) != '.env') {
              return null;
            }
            final bytes = Uint8List.fromList(
              utf8.encode('ENVIRONMENT=development\n'),
            );
            return ByteData.view(bytes.buffer);
          });
    }

    Future<void> boot(WidgetTester tester) async {
      final flutterBefore = FlutterError.onError;
      final platformBefore = PlatformDispatcher.instance.onError;
      app.debugForgetUncaughtErrorHandlers();
      addTearDown(() {
        app.debugForgetUncaughtErrorHandlers();
        FlutterError.onError = flutterBefore;
        PlatformDispatcher.instance.onError = platformBefore;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMessageHandler('flutter/assets', null);
      });
      installEnvironment();
      await tester.runAsync(
        () => app
            .bootstrap(createContainer: createContainer)
            .timeout(
              const Duration(seconds: 5),
            ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('healthy startup restores locale without default backends', (
      tester,
    ) async {
      regular.values.addAll({'language': 'vi', 'user_name': 'regular-user'});

      await boot(tester);

      expect(find.byType(app.MyApp), findsOneWidget);
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byKey(StartupFailureApp.bodyKey), findsNothing);
      expect(containers.single.read(localeStateProvider).languageCode, 'vi');
      expect(regular.values['username'], 'regular-user');
      expect(
        secure.values[StorageVersion.versionKey],
        '${StorageVersion.current}',
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('initialization failure reaches the retryable startup screen', (
      tester,
    ) async {
      secure.failInitialization = true;

      await boot(tester);

      expect(find.byKey(StartupFailureApp.bodyKey), findsOneWidget);
      expect(find.textContaining('secure unavailable'), findsOneWidget);
      expect(disposedContainers, contains(containers.single));
      expect(secure.values, isEmpty);

      secure.failInitialization = false;
      await tester.runAsync(() async {
        await tester.tap(find.byKey(StartupFailureApp.retryKey));
        await app.bootstrap(createContainer: createContainer);
      });
      await tester.pumpAndSettle();

      expect(containers, hasLength(2));
      expect(find.byType(app.MyApp), findsOneWidget);
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(
        secure.values[StorageVersion.versionKey],
        '${StorageVersion.current}',
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}
