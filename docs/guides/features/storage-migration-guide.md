# Storage Migration Guide

This guide explains how to use and extend the storage migration system in your Flutter app.

## Overview

The storage migration system allows you to safely update your storage schema when your app evolves. It ensures that:

- Data is migrated gracefully without loss
- Migrations run automatically on app startup
- Both regular and secure storage are supported
- All migration activities are logged
- Errors are handled gracefully

## Architecture

The migration system consists of:

1. **StorageVersion** - Defines version constants and keys
2. **StorageMigration** - Abstract base class for migrations
3. **MigrationExecutor** - Executes migrations in sequence
4. **MigrationRegistry** - Central registry of all migrations
5. **StorageMigrationService** - Coordinates migrations for both storage types

## How It Works

1. On app startup, `storageInitializationProvider` runs
2. It resolves `storageMigrationServiceProvider` and awaits its initialization/migrations
3. The service checks the current storage version
4. If migrations are needed, they execute in sequence
5. Version is updated after each successful migration
6. All activities are logged

For replacement backends, use the [complete storage wiring recipe](../../api/core/storage.md#replace-storage-including-startup-migrations). It covers explicit initialization, both migration stores, feature/token ports and the default HTTP-cache boundary; overriding feature stores alone does not redirect startup.

## Creating a Migration

### Step 1: Create Migration Class

Create a new file in `lib/core/storage/migration/migrations/`:

```dart
import 'package:flutter_starter/core/storage/migration/storage_migration.dart';
import 'package:flutter_starter/core/storage/storage_service.dart';

/// Moves user settings to the v3 format.
class MigrationV2ToV3 extends StorageMigration {
  @override
  int get fromVersion => 2;

  @override
  int get toVersion => 3;

  @override
  String get description => 'Migrate user settings to new format';

  @override
  Future<void> migrate(IStorageService storage) async {
    // Your migration logic here
    // Example: Rename a key. Read legacy keys through readLegacy and wrap
    // every write and removal in requirePersisted - see "Reading Legacy
    // Values" below.
    final oldValue = await readLegacy(storage, 'old_key');
    if (oldValue != null) {
      await requirePersisted(
        storage.setString('new_key', oldValue),
        'new_key',
      );
      await requirePersisted(storage.remove('old_key'), 'old_key');
    }
  }
}
```

### Step 2: Register Migration

Add your migration to `MigrationRegistry`:

```dart
// lib/core/storage/migration/migration_registry.dart
static List<StorageMigration> get migrations => [
  MigrationV1ToV2(),
  MigrationV2ToV3(), // Add your new migration
  // ... more migrations
];
```

### Step 3: Update Version

Update `StorageVersion.current`:

```dart
// lib/core/storage/storage_version.dart
class StorageVersion {
  static const int current = 3; // Update to new version
  // ...
}
```

### Step 4: Update the tests that pin the schema

`very_good_analysis` requires the doc comment on the class above
(`public_member_api_docs`). With Steps 1-3 done, `flutter analyze` is clean,
and these tests fail because they were written against a v2 schema with a
single v1 -> v2 step. Update each to the new version and chain:

| Test file | Failing tests | What it pins |
|---|---|---|
| `test/core/storage/storage_version_test.dart` | `current version is expected` | `StorageVersion.current` is 2 |
| `test/core/storage/migration/migration_executor_test.dart` | `sets initial version for first install`, `returns current version when already at target`, `runs migrations when version is behind`, `runs migrations in correct order`, `handles corrupted version gracefully` | the executor ends at version 2 |
| `test/core/storage/migration/migration_read_failure_test.dart` | `a genuinely empty store is still stamped initial and migrated`, `control: with reads working, a store at v2 is left alone` | a store at v2 is current |
| `test/core/storage/secure_storage_string_list_test.dart` | the two `MigrationV1ToV2 over secure storage` tests | a v1 store ends at v2 |

`migration_registry_test.dart` keeps passing: it walks whatever chain the
registry holds, and fails only when that chain has a gap.

## Migration Patterns

### Reading Legacy Values

Do not read a legacy key with `getString` or `containsKey` on secure
storage. `SecureStorageService.getString` returns `null` when the Keychain or
Keystore read throws, and `containsKey` returns `false` - the same answers as
a missing key. A migration that trusts them takes an unreadable value (for
example, a Keystore key lost after an Android backup restore) as "nothing to
migrate", the stamp still advances, and that value is never migrated.

A storage that hides read failures implements `IStrictStringRead`, whose
`getStringOrThrow` throws instead. Read through it, so a failed read fails the
migration and the stamp stays where it was; the next launch tries again. The
patterns below use these helpers:

```dart
import 'package:flutter_starter/core/storage/migration/storage_migration.dart';
import 'package:flutter_starter/core/storage/storage_service.dart';

/// Reads [key]; a failed read throws instead of looking like a missing key.
Future<String?> readLegacy(IStorageService storage, String key) async {
  if (storage is! IStrictStringRead) return await storage.getString(key);
  try {
    return await (storage as IStrictStringRead).getStringOrThrow(key);
  } on Object catch (error, stackTrace) {
    throw MigrationException(
      'Could not read $key; not advancing the schema',
      originalError: error,
      stackTrace: stackTrace,
    );
  }
}

/// Whether [key] is stored; a failed read throws instead of answering false.
Future<bool> hasLegacy(IStorageService storage, String key) async {
  if (storage is IStrictStringRead) {
    return await readLegacy(storage, key) != null;
  }
  return await storage.containsKey(key);
}

/// Fails the migration when storage rejects a write or a removal of [key].
Future<void> requirePersisted(Future<bool> mutation, String key) async {
  if (!await mutation) {
    throw MigrationException(
      'Storage rejected the change to $key; not advancing the schema',
    );
  }
}
```

Writes need the same care as reads. `SecureStorageService` reports a rejected
Keychain or Keystore write as `false` instead of throwing, and
`MigrationRegistry.secureStorageMigrations` runs over it. A migration that
ignores that `false` deletes the source key after a write that never
happened, the stamp advances, and the value is gone for good. Wrap every
write and removal in `requirePersisted`, so a rejected one fails the
migration before anything is deleted and the next launch tries again.
`MigrationV1ToV2` does the same with its private `_requirePersisted`.

`StorageService` over SharedPreferences needs no strict read: its reads
already throw on failure, so the helpers pass it straight through.
`MigrationV1ToV2` does the same with its private `_readString` and
`_containsKey`.

### Renaming Keys

```dart
final oldValue = await readLegacy(storage, 'old_key');
if (oldValue != null) {
  await requirePersisted(storage.setString('new_key', oldValue), 'new_key');
  await requirePersisted(storage.remove('old_key'), 'old_key');
}
```

### Transforming Data

```dart
final oldTheme = await readLegacy(storage, 'theme');
if (oldTheme != null) {
  String newTheme;
  switch (oldTheme.toLowerCase()) {
    case 'dark':
      newTheme = 'dark';
    case 'light':
      newTheme = 'light';
    default:
      newTheme = 'system';
  }
  await requirePersisted(storage.setString('theme_mode', newTheme), 'theme_mode');
  await requirePersisted(storage.remove('theme'), 'theme');
}
```

### Migrating Lists

Changing the *type* stored under a key is the one pattern that is not safely
re-runnable by default. `StorageService.getString` on a key that now holds a
`List<String>` throws a `CacheException` coded `invalidPreferenceTypeCode`;
a backend that casts the stored value blindly throws a `TypeError` instead -
an `Error`, not an `Exception`, so `on Exception` handlers do not catch it.

Prefer a new key:

```dart
final oldTags = await readLegacy(storage, 'user_tags');
if (oldTags != null) {
  await requirePersisted(
    storage.setStringList(
      'tags',
      oldTags.split(',').map((e) => e.trim()).toList(),
    ),
    'tags',
  );
  await requirePersisted(storage.remove('user_tags'), 'user_tags');
}
```

If you must reuse the key, guard the read so a second run sees nothing to do,
and let every other failure propagate - this is what `MigrationV1ToV2` does:

```dart
Future<String?> _readLegacyString(IStorageService storage, String key) async {
  try {
    return await readLegacy(storage, key);
  } on CacheException catch (error) {
    if (error.code != invalidPreferenceTypeCode) rethrow;
    return null; // already converted by an earlier run
    // A backend that casts the stored value blindly throws TypeError instead.
    // ignore: avoid_catching_errors
  } on TypeError {
    return null;
  }
}
```

### Adding Default Values

```dart
final hasSyncInterval = await hasLegacy(storage, 'sync_interval_minutes');
if (!hasSyncInterval) {
  await requirePersisted(storage.setInt('sync_interval_minutes', 15), 'sync_interval_minutes');
}
```

Seed only keys whose absence means "not set up yet", never a user choice.
A fresh install runs every migration from v1, so a seeded preference is
indistinguishable from one the user made. Seeding `language = 'en'` here
used to override the device language on every first launch.

### Cleaning Up Deprecated Keys

```dart
final deprecatedKeys = ['old_setting_1', 'old_setting_2'];
for (final key in deprecatedKeys) {
  if (await hasLegacy(storage, key)) {
    await requirePersisted(storage.remove(key), key);
  }
}
```

## Best Practices

### 1. Idempotent Migrations

Migrations should be idempotent - running them multiple times should produce the same result:

```dart
// Good: Checks if key exists before migrating
final oldValue = await readLegacy(storage, 'old_key');
if (oldValue != null) {
  await requirePersisted(storage.setString('new_key', oldValue), 'new_key');
  await requirePersisted(storage.remove('old_key'), 'old_key');
}

// Bad: Doesn't check, might fail on second run
await storage.setString('new_key', await storage.getString('old_key'));
await storage.remove('old_key');
```

### 2. Handle Missing Data

Always check for null values, and read through `readLegacy` so that `null`
means the key is missing, not that the read failed:

```dart
final value = await readLegacy(storage, 'key');
if (value != null) {
  // Process value
}
```

### 3. Error Handling

The migration system handles errors automatically, but you can add custom validation:

```dart
@override
Future<bool> canMigrate(IStorageService storage) async {
  // Custom validation logic
  final requiredKey = await readLegacy(storage, 'required_key');
  if (requiredKey == null) {
    return false; // Cannot migrate without required data
  }
  return await super.canMigrate(storage);
}
```

### 4. Test Your Migrations

Always write tests for your migrations. `execute` refuses to run unless the
stored version is the migration's `fromVersion`, and an empty store reads as
version 1, so stamp it first:

```dart
test('migration renames key correctly', () async {
  final migration = MigrationV2ToV3();
  await storage.setString(
    StorageVersion.versionKey,
    '${migration.fromVersion}',
  );
  await storage.setString('old_key', 'value');

  await migration.execute(storage);

  expect(await storage.getString('new_key'), equals('value'));
  expect(await storage.containsKey('old_key'), isFalse);
  expect(
    await storage.getString(StorageVersion.versionKey),
    '${migration.toVersion}',
  );
});
```

## Failure Modes

The executor fails loudly rather than reporting a success it cannot back up.
Each of these throws out of `migrateAll()`, and `main.dart` catches it and
shows `StartupFailureApp` instead of leaving a blank window:

| Situation | Result |
|---|---|
| No migration registered for the stored version | `MigrationPathException` |
| Gap mid-chain (v1->v2 and v3->v4 registered, current 4) | `MigrationPathException`, thrown before any migration runs |
| A registered migration jumps past `StorageVersion.current` | `MigrationPathException` |
| Stored version is newer than `StorageVersion.current` | `StorageDowngradeException` |
| Stored version equals `StorageVersion.current` | Success, nothing runs |
| A migration throws | `MigrationExecutionException` |
| The version stamp write is rejected | `MigrationException` -> `MigrationExecutionException` |

For `MigrationPathException` and `StorageDowngradeException` the screen offers
no Try again and says an update to the app is needed: the same build fails the
same way on every attempt, and only a build that can read the stored data
fixes it. Every other failure keeps Try again.

The chain is planned in full before the first migration runs, so a gap never
leaves storage half-migrated. `migration_registry_test.dart` walks the same
chain, which means bumping `StorageVersion.current` without registering the
matching migration fails CI rather than a user's device.

`SecureStorageService` swallows platform errors and returns `false`. The
version stamp write therefore checks its return value: an unavailable Keychain
is a migration failure, not a silent no-op that re-runs on every launch.

## Storage-Specific Migrations

If you need different migrations for regular vs secure storage, override the registry methods:

```dart
// lib/core/storage/migration/migration_registry.dart
static List<StorageMigration> get regularStorageMigrations => [
  MigrationV1ToV2(),
  MigrationV2ToV3(),
];

static List<StorageMigration> get secureStorageMigrations => [
  MigrationV1ToV2(),
  SecureStorageMigrationV2ToV3(), // Different migration for secure storage
];
```

## Manual Migration Execution

If you need to run migrations manually (e.g., for testing):

```dart
final migrationService = StorageMigrationService(
  storageService: storageService,
  secureStorageService: secureStorageService,
  loggingService: loggingService,
);

// Migrate both storage types
await migrationService.migrateAll();

// Or migrate individually
await migrationService.migrateRegular();
await migrationService.migrateSecure();
```

## Troubleshooting

### Migration Not Running

1. Check that migration is registered in `MigrationRegistry`
2. Verify `StorageVersion.current` is updated
3. Check logs for migration errors
4. Ensure `storageInitializationProvider` is awaited in main

### Migration Fails

1. Check logs for detailed error messages
2. Verify migration logic handles edge cases
3. Test migration with sample data
4. Ensure migration is idempotent

### Version Mismatch

If startup fails with a version mismatch:

1. Check that all migrations update version correctly
2. Verify migration chain is complete (no gaps) - see Failure Modes above
3. Check for corrupted version data
4. On secure storage, confirm the Keychain (iOS/macOS) or the Android Keystore
   is actually writable; a rejected version write now fails the migration

## Testing

The migration system includes comprehensive tests:

- `test/core/storage/migration/storage_migration_test.dart` - Tests migration base class
- `test/core/storage/migration/migration_executor_test.dart` - Tests executor
- `test/core/storage/storage_migration_service_test.dart` - Tests service

Run tests with:

```bash
flutter test test/core/storage/migration/ \
  test/core/storage/storage_migration_service_test.dart
```

## Example: Complete Migration

Here's a complete example of migrating from v1 to v2, using `readLegacy`,
`hasLegacy` and `requirePersisted` from "Reading Legacy Values":

```dart
class MigrationV1ToV2 extends StorageMigration {
  @override
  int get fromVersion => 1;

  @override
  int get toVersion => 2;

  @override
  String get description => 'Migrate user preferences to new format';

  @override
  Future<void> migrate(IStorageService storage) async {
    // 1. Rename key
    final oldUserName = await readLegacy(storage, 'user_name');
    if (oldUserName != null) {
      await requirePersisted(storage.setString('username', oldUserName), 'username');
      await requirePersisted(storage.remove('user_name'), 'user_name');
    }

    // 2. Transform data
    final oldTheme = await readLegacy(storage, 'theme');
    if (oldTheme != null) {
      final newTheme = _transformTheme(oldTheme);
      await requirePersisted(storage.setString('theme_mode', newTheme), 'theme_mode');
      await requirePersisted(storage.remove('theme'), 'theme');
    }

    // 3. Add defaults (never for a user choice; see "Adding Default Values")
    if (!await hasLegacy(storage, 'sync_interval_minutes')) {
      await requirePersisted(storage.setInt('sync_interval_minutes', 15), 'sync_interval_minutes');
    }

    // 4. Clean up deprecated keys
    await requirePersisted(storage.remove('deprecated_key'), 'deprecated_key');
  }

  String _transformTheme(String oldTheme) {
    switch (oldTheme.toLowerCase()) {
      case 'dark':
        return 'dark';
      case 'light':
        return 'light';
      default:
        return 'system';
    }
  }
}
```

## Summary

The storage migration system provides a robust, maintainable way to handle schema changes. By following the patterns and best practices outlined in this guide, you can ensure smooth transitions for your users as your app evolves.


