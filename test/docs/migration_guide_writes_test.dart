// The storage-migration guide taught `await storage.setString(new, v);
// await storage.remove(old);` and discarded both results. SecureStorageService
// reports a rejected Keychain/Keystore write as `false`, so a migration copied
// from the guide deleted the only copy after a write that never happened, and
// execute() then advanced the schema: the value was gone for good.
//
// The guide's helpers and its Step 1 migration are quoted below line for line
// (the first two tests keep them in step) and run over a store that rejects
// the new key's write.

import 'dart:io';

import 'package:flutter_starter/core/storage/migration/storage_migration.dart';
import 'package:flutter_starter/core/storage/storage_service.dart';
import 'package:flutter_starter/core/storage/storage_version.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/in_memory_stores.dart';

// BEGIN helpers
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
// END helpers

// BEGIN step1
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
// END step1

/// Rejects writes to [rejectedKey] the way SecureStorageService does: by
/// returning false, not by throwing.
class _RejectingStorage extends InMemoryStorage {
  _RejectingStorage(this.rejectedKey);

  final String rejectedKey;

  @override
  Future<bool> setString(String key, String value) async {
    if (key == rejectedKey) return false;
    return await super.setString(key, value);
  }
}

/// The code between the BEGIN/END [name] markers in this file.
String _quoted(String source, String name) {
  final match = RegExp(
    '// BEGIN $name\\n(.*?)\\n// END $name',
    dotAll: true,
  ).firstMatch(source);
  expect(match, isNotNull, reason: 'BEGIN/END $name markers not found');
  return match!.group(1)!;
}

/// The guide's text from [start] to the end of its fenced block.
String _documented(String guide, String start) {
  final at = guide.indexOf(start);
  expect(at, isNot(-1), reason: '`$start` not found in the guide');
  return guide.substring(at, guide.indexOf('\n```', at));
}

void main() {
  final guide = File(
    'docs/guides/features/storage-migration-guide.md',
  ).readAsStringSync();
  final source = File(
    'test/docs/migration_guide_writes_test.dart',
  ).readAsStringSync();

  test('the guide quotes the helpers as this test runs them', () {
    expect(
      _documented(guide, '/// Reads [key]; a failed read throws'),
      _quoted(source, 'helpers'),
    );
  });

  test('the guide quotes the Step 1 migration as this test runs it', () {
    expect(
      _documented(guide, '/// Moves user settings to the v3 format.'),
      _quoted(source, 'step1'),
    );
  });

  test('a rejected write fails the migration, keeps the source key and '
      'leaves the schema version alone', () async {
    final storage = _RejectingStorage('new_key');
    await storage.setString(StorageVersion.versionKey, '2');
    await storage.setString('old_key', 'value');

    await expectLater(
      MigrationV2ToV3().execute(storage),
      throwsA(isA<MigrationException>()),
    );

    expect(await storage.getString('old_key'), 'value');
    expect(await storage.getString('new_key'), isNull);
    expect(await storage.getString(StorageVersion.versionKey), '2');
  });

  test('an accepted write migrates and advances the schema', () async {
    final storage = InMemoryStorage();
    await storage.setString(StorageVersion.versionKey, '2');
    await storage.setString('old_key', 'value');

    await MigrationV2ToV3().execute(storage);

    expect(await storage.getString('old_key'), isNull);
    expect(await storage.getString('new_key'), 'value');
    expect(await storage.getString(StorageVersion.versionKey), '3');
  });
}
