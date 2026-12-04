import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_starter/core/network/interceptors/cache_interceptor.dart';
import 'package:flutter_test/flutter_test.dart';
import '../../../test/helpers/in_memory_stores.dart';

class HeldStorage extends InMemoryStorage {
  final bodyWritten = Completer<void>();
  final releaseBody = Completer<void>();
  @override
  Future<bool> setString(String key, String value) async {
    final success = await super.setString(key, value);
    if (RegExp(r'^http_cache_[0-9a-f]{64}$').hasMatch(key)) {
      bodyWritten.complete();
      await releaseBody.future;
    }
    return success;
  }
}

void main() {
  test('clearCache must not let an in-flight write repopulate the cleared cache', () async {
    final storage = HeldStorage();
    final cache = CacheInterceptor(storageService: storage);
    final request = RequestOptions(path: 'https://example.invalid/public', method: 'GET');
    final write = cache.onResponse(Response<dynamic>(
      requestOptions: request, statusCode: 200, data: {'version': 'old-context'},
    ), ResponseInterceptorHandler());
    await storage.bodyWritten.future;
    await cache.clearCache();
    storage.releaseBody.complete();
    await write;
    final keys = storage.values.keys.where((key) => RegExp(r'^http_cache_[0-9a-f]{64}$').hasMatch(key)).toList();
    print('Persisted after clear completed and old write settled: ${storage.values}');
    expect(keys, isEmpty);
  });
}
