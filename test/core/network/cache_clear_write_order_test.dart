import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_starter/core/network/interceptors/cache_interceptor.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/in_memory_stores.dart';

final _bodyKey = RegExp(r'^http_cache_[0-9a-f]{64}$');

class _HeldStorage extends InMemoryStorage {
  _HeldStorage({required this.holdTimestamp});

  final bool holdTimestamp;
  final entered = Completer<void>();
  final release = Completer<void>();

  @override
  Future<bool> setString(String key, String value) async {
    final saved = await super.setString(key, value);
    final selected = holdTimestamp
        ? key.startsWith('http_cache_timestamp_')
        : _bodyKey.hasMatch(key);
    if (selected && !entered.isCompleted) {
      entered.complete();
      await release.future;
    }
    return saved;
  }
}

class _FailingStorage extends InMemoryStorage {
  bool failBody = true;
  bool failClear = false;

  @override
  Future<bool> setString(String key, String value) async {
    if (failBody && _bodyKey.hasMatch(key)) {
      failBody = false;
      throw StateError('body write failed');
    }
    return await super.setString(key, value);
  }

  @override
  Future<bool> remove(String key) async {
    if (failClear && key == 'http_cache_index') {
      failClear = false;
      throw StateError('clear failed');
    }
    return await super.remove(key);
  }
}

Future<void> _response(
  CacheInterceptor cache,
  String path, {
  bool noStore = false,
}) => cache.onResponse(
  Response<dynamic>(
    requestOptions: RequestOptions(
      path: 'https://example.invalid/$path',
      method: 'GET',
    ),
    statusCode: 200,
    data: {'path': path},
    headers: Headers.fromMap({
      if (noStore) 'cache-control': ['no-store'],
    }),
  ),
  ResponseInterceptorHandler(),
);

void _expectEmpty(InMemoryStorage storage) {
  expect(
    storage.values.keys.where((key) => key.startsWith('http_cache_')),
    isEmpty,
  );
}

void main() {
  for (final timestamp in [false, true]) {
    test(
      'clear includes an existing ${timestamp ? 'timestamp' : 'body'} write',
      () async {
        final storage = _HeldStorage(holdTimestamp: timestamp);
        final cache = CacheInterceptor(storageService: storage);
        final write = _response(cache, 'old');
        await storage.entered.future;
        final clear = cache.clearCache();
        await pumpEventQueue();
        storage.release.complete();
        await Future.wait([write, clear]);

        _expectEmpty(storage);
        expect(storage.values['cache_rule_version'], isNull);
        await _response(cache, 'new');
        expect(storage.values.keys.where(_bodyKey.hasMatch), hasLength(1));
        await cache.clearCache();
        _expectEmpty(storage);
      },
    );
  }

  test('clear includes concurrent entries queued before it', () async {
    final storage = _HeldStorage(holdTimestamp: false);
    final cache = CacheInterceptor(storageService: storage);
    final first = _response(cache, 'first');
    await storage.entered.future;
    final second = _response(cache, 'second');
    await pumpEventQueue();
    final clear = cache.clearCache();
    await pumpEventQueue();
    storage.release.complete();
    await Future.wait([first, second, clear]);
    _expectEmpty(storage);
  });

  test('no-store eviction cannot split a previously started write', () async {
    final storage = _HeldStorage(holdTimestamp: false);
    final cache = CacheInterceptor(storageService: storage);
    final write = _response(cache, 'same');
    await storage.entered.future;
    final eviction = _response(cache, 'same', noStore: true);
    await pumpEventQueue();
    storage.release.complete();
    await Future.wait([write, eviction]);
    _expectEmpty(storage);
  });

  test('failed writes and clears do not wedge later mutations', () async {
    final storage = _FailingStorage();
    final cache = CacheInterceptor(storageService: storage);
    await _response(cache, 'failed');
    await _response(cache, 'kept');
    expect(storage.values.keys.where(_bodyKey.hasMatch), hasLength(1));
    storage.failClear = true;
    await expectLater(cache.clearCache(), throwsStateError);
    await _response(cache, 'fresh');
    await cache.clearCache();
    _expectEmpty(storage);
  });
}
