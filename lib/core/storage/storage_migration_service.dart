import 'package:flutter_starter/core/logging/logging_service.dart';
import 'package:flutter_starter/core/storage/migration/migration_executor.dart';
import 'package:flutter_starter/core/storage/migration/migration_registry.dart';
import 'package:flutter_starter/core/storage/secure_storage_service.dart';
import 'package:flutter_starter/core/storage/storage_service.dart';

/// Service for managing storage migrations
///
/// This service coordinates migrations for both regular and secure storage.
/// It should be called during app initialization to ensure all storage
/// is migrated to the current schema version.
///
/// Usage:
/// ```dart
/// final migrationService = StorageMigrationService(
///   storageService: storageService,
///   secureStorageService: secureStorageService,
///   loggingService: loggingService,
/// );
/// await migrationService.migrateAll();
/// ```
class StorageMigrationService {
  /// Creates a [StorageMigrationService] instance
  ///
  /// [storageService] - Service for non-sensitive data
  /// [secureStorageService] - Service for sensitive data
  /// [loggingService] - Service for logging migration activities
  StorageMigrationService({
    required StorageService storageService,
    required SecureStorageService secureStorageService,
    required LoggingService loggingService,
  }) : this.withStores(
         storageService: storageService,
         secureStorageService: secureStorageService,
         loggingService: loggingService,
         initializeRegularStorage: storageService.init,
         initializeSecureStorage: _alreadyInitialized,
       );

  /// Coordinates migrations over replacement stores without native backends.
  ///
  /// Each initializer is awaited before its store is read or migrated. An
  /// already ready or lazy store supplies an explicit no-op. Initialization
  /// and migration failures propagate to the startup failure handler.
  ///
  /// Reads must distinguish missing values from failures. A store whose
  /// getString hides errors must also implement [IStrictStringRead]; the
  /// migration executor preserves that capability on the original instance.
  /// Writes/deletes returning false are failures. The secure store must keep
  /// credentials in an appropriately protected backend.
  StorageMigrationService.withStores({
    required this.storageService,
    required this.secureStorageService,
    required this.loggingService,
    required Future<void> Function() initializeRegularStorage,
    required Future<void> Function() initializeSecureStorage,
  }) : _initializeRegularStorage = initializeRegularStorage,
       _initializeSecureStorage = initializeSecureStorage;

  /// Store for non-sensitive data; SharedPreferences by default.
  final IStorageService storageService;

  /// Store for sensitive data; flutter_secure_storage by default.
  final IStorageService secureStorageService;

  final Future<void> Function() _initializeRegularStorage;
  final Future<void> Function() _initializeSecureStorage;

  static Future<void> _alreadyInitialized() async {}

  /// Logging service for migration activities
  final LoggingService loggingService;

  /// Execute migrations for both storage services
  ///
  /// This method:
  /// 1. Initializes and migrates regular storage
  /// 2. Initializes and migrates secure storage
  /// 3. Verifies both schema versions through the migration executor
  /// 4. Handles errors gracefully
  ///
  /// Returns a map with migration results for each storage type
  Future<Map<String, int>> migrateAll() async {
    final results = <String, int>{};

    try {
      // Initialize storage services
      await _initializeRegularStorage();

      // Migrate regular storage
      loggingService.info('Starting regular storage migration');
      final regularMigrations = MigrationRegistry.regularStorageMigrations;
      final regularExecutor = MigrationExecutor(
        storage: storageService,
        loggingService: loggingService,
        migrations: regularMigrations,
      );
      results['regular'] = await regularExecutor.execute();

      // Initialize secure storage only after regular migration succeeds.
      await _initializeSecureStorage();

      // Migrate secure storage
      loggingService.info('Starting secure storage migration');
      final secureMigrations = MigrationRegistry.secureStorageMigrations;
      final secureExecutor = MigrationExecutor(
        storage: secureStorageService,
        loggingService: loggingService,
        migrations: secureMigrations,
      );
      results['secure'] = await secureExecutor.execute();

      loggingService.info('All storage migrations completed', context: results);
    } catch (e, stackTrace) {
      loggingService.error(
        'Storage migration failed',
        error: e,
        stackTrace: stackTrace,
        context: {
          'regular_version': results['regular'],
          'secure_version': results['secure'],
        },
      );
      // Re-throw to allow caller to handle
      rethrow;
    }

    return results;
  }

  /// Execute migrations for regular storage only
  Future<int> migrateRegular() async {
    await _initializeRegularStorage();
    final migrations = MigrationRegistry.regularStorageMigrations;
    final executor = MigrationExecutor(
      storage: storageService,
      loggingService: loggingService,
      migrations: migrations,
    );
    return await executor.execute();
  }

  /// Execute migrations for secure storage only
  Future<int> migrateSecure() async {
    await _initializeSecureStorage();
    final migrations = MigrationRegistry.secureStorageMigrations;
    final executor = MigrationExecutor(
      storage: secureStorageService,
      loggingService: loggingService,
      migrations: migrations,
    );
    return await executor.execute();
  }
}
