// IKeyValueStore reports a write it did not make by returning false rather
// than throwing. The local overrides ignored that, so setting, clearing or
// clearing every override returned Success while nothing changed on disk.

import 'package:flutter_starter/core/errors/failures.dart';
import 'package:flutter_starter/core/utils/result.dart';
import 'package:flutter_starter/features/feature_flags/data/datasources/feature_flags_local_datasource.dart';
import 'package:flutter_starter/features/feature_flags/data/datasources/feature_flags_remote_datasource.dart';
import 'package:flutter_starter/features/feature_flags/data/repositories/feature_flags_repository_impl.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/in_memory_stores.dart';

class _MockRemote extends Mock implements FeatureFlagsRemoteDataSource {}

/// A store that, once [rejecting] is set, answers false to every write and
/// removal without performing it.
class _RejectingStore extends InMemoryKeyValueStore {
  bool rejecting = false;

  @override
  Future<bool> setString(String key, String value) async =>
      !rejecting && await super.setString(key, value);

  @override
  Future<bool> setStringList(String key, List<String> value) async =>
      !rejecting && await super.setStringList(key, value);

  @override
  Future<bool> remove(String key) async =>
      !rejecting && await super.remove(key);
}

void main() {
  late _RejectingStore store;
  late FeatureFlagsRepositoryImpl repository;

  setUp(() {
    store = _RejectingStore();
    repository = FeatureFlagsRepositoryImpl(
      remoteDataSource: _MockRemote(),
      localDataSource: FeatureFlagsLocalDataSourceImpl(storageService: store),
    );
  });

  test('setLocalOverride fails when the store rejects the write', () async {
    store.rejecting = true;

    final result = await repository.setLocalOverride(
      'new_checkout',
      value: true,
    );

    expect(result, isA<ResultFailure<void>>());
    expect((result as ResultFailure<void>).failure, isA<CacheFailure>());
    expect(store.values, isEmpty);
  });

  test('clearLocalOverride fails when the store rejects the removal', () async {
    expect(
      await repository.setLocalOverride('new_checkout', value: true),
      isA<Success<void>>(),
    );
    store.rejecting = true;

    final result = await repository.clearLocalOverride('new_checkout');

    expect(result, isA<ResultFailure<void>>());
    expect((result as ResultFailure<void>).failure, isA<CacheFailure>());
    expect(store.values['feature_flag_override_new_checkout'], 'true');
  });

  test(
    'clearAllLocalOverrides fails when the store rejects the removal',
    () async {
      expect(
        await repository.setLocalOverride('new_checkout', value: true),
        isA<Success<void>>(),
      );
      store.rejecting = true;

      final result = await repository.clearAllLocalOverrides();

      expect(result, isA<ResultFailure<void>>());
      expect((result as ResultFailure<void>).failure, isA<CacheFailure>());
      expect(store.values, isNotEmpty);
    },
  );

  test('accepted writes still succeed', () async {
    expect(
      await repository.setLocalOverride('new_checkout', value: true),
      isA<Success<void>>(),
    );
    expect(
      await repository.clearLocalOverride('new_checkout'),
      isA<Success<void>>(),
    );
    expect(await repository.clearAllLocalOverrides(), isA<Success<void>>());
  });
}
