import 'dart:async';

import 'package:flutter_starter/core/constants/api_endpoints.dart';
import 'package:flutter_starter/core/contracts/network_contracts.dart';
import 'package:flutter_starter/core/di/providers.dart' as core;
import 'package:flutter_starter/core/errors/exceptions.dart';
import 'package:flutter_starter/core/network/api_client.dart';
import 'package:flutter_starter/core/network/request_cancellation.dart'
    as legacy;
import 'package:flutter_starter/core/utils/result.dart';
import 'package:flutter_starter/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:flutter_starter/features/auth/di/auth_providers.dart';
import 'package:flutter_starter/main.dart' as app;
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/in_memory_stores.dart';

class _AlternateClient implements INetworkClient {
  _AlternateClient(this.onSend);

  final Future<NetworkResponse<dynamic>> Function(NetworkRequest) onSend;
  final requests = <NetworkRequest>[];

  @override
  Future<NetworkResponse<dynamic>> send(NetworkRequest request) async {
    requests.add(request);
    return await onSend(request);
  }
}

class _ResponseCache implements IHttpResponseCache {
  final bodies = <String, Object?>{};
  int clears = 0;

  @override
  Future<void> clearCache() async {
    clears++;
    bodies.clear();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'every facade verb routes its complete request to the injected port',
    () async {
      const response = NetworkResponse<dynamic>(
        statusCode: 202,
        data: {'source': 'alternate'},
        headers: {
          'x-transport': ['alternate'],
        },
      );
      final transport = _AlternateClient((_) async => response);
      final cache = _ResponseCache();
      final client = ApiClient.withTransport(
        networkClient: transport,
        responseCache: cache,
      );
      final cancellation = RequestCancellation();
      final body = <String, dynamic>{'title': 'value'};
      final query = <String, dynamic>{'page': 2, 'active': true};
      final headers = <String, String>{'X-Request': 'value'};
      final calls =
          <(NetworkMethod, Future<NetworkResponse<dynamic>> Function())>[
            (
              NetworkMethod.get,
              () => client.get(
                '/resource',
                queryParameters: query,
                headers: headers,
                cancellation: cancellation,
              ),
            ),
            (
              NetworkMethod.post,
              () => client.post(
                '/resource',
                data: body,
                queryParameters: query,
                headers: headers,
                cancellation: cancellation,
              ),
            ),
            (
              NetworkMethod.put,
              () => client.put(
                '/resource',
                data: body,
                queryParameters: query,
                headers: headers,
                cancellation: cancellation,
              ),
            ),
            (
              NetworkMethod.patch,
              () => client.patch(
                '/resource',
                data: body,
                queryParameters: query,
                headers: headers,
                cancellation: cancellation,
              ),
            ),
            (
              NetworkMethod.delete,
              () => client.delete(
                '/resource',
                data: body,
                queryParameters: query,
                headers: headers,
                cancellation: cancellation,
              ),
            ),
          ];

      for (final (method, invoke) in calls) {
        expect(await invoke(), same(response));
        final request = transport.requests.last;
        expect(request.method, method);
        expect(request.path, '/resource');
        expect(request.queryParameters, same(query));
        expect(request.headers, same(headers));
        expect(request.cancellation, same(cancellation));
        expect(request.body, method == NetworkMethod.get ? isNull : same(body));
      }
      expect(transport.requests, hasLength(5));
      expect(client.networkClient, same(transport));
      expect(client.responseCache, same(cache));
      await client.responseCache.clearCache();
      expect(cache.clears, 1);
      expect(() => client.dio, throwsA(isA<UnsupportedError>()));
    },
  );

  test(
    'a generic transport receives cancellation through the request',
    () async {
      final sent = Completer<NetworkRequest>();
      final transport = _AlternateClient((request) async {
        sent.complete(request);
        await request.cancellation!.whenCancelled;
        throw const NetworkError(
          message: 'Cancelled by caller',
          code: 'REQUEST_CANCELLED',
        );
      });
      final client = ApiClient.withTransport(
        networkClient: transport,
        responseCache: _ResponseCache(),
      );
      // Existing imports and the contract's new import resolve the same type.
      final cancellation = legacy.RequestCancellation();
      final check = expectLater(
        client.get('/slow', cancellation: cancellation),
        throwsA(
          isA<NetworkException>().having(
            (e) => e.code,
            'code',
            'REQUEST_CANCELLED',
          ),
        ),
      );
      expect((await sent.future).cancellation, same(cancellation));
      cancellation.cancel('screen disposed');
      await check;
    },
  );

  test('an alternate client keeps domain exceptions unchanged', () async {
    const error = ServerException(
      'unavailable',
      code: 'SERVER',
      statusCode: 503,
    );
    final client = ApiClient.withTransport(
      networkClient: _AlternateClient((_) async => throw error),
      responseCache: _ResponseCache(),
    );
    await expectLater(client.get('/error'), throwsA(same(error)));
  });

  test(
    'boundary errors keep their code and readable status description',
    () async {
      const error = NetworkError(
        message: 'offline',
        code: 'OFFLINE',
        statusCode: 503,
      );
      final client = ApiClient.withTransport(
        networkClient: _AlternateClient((_) async => throw error),
        responseCache: _ResponseCache(),
      );
      await expectLater(
        client.get('/error'),
        throwsA(
          isA<NetworkException>()
              .having((e) => e.code, 'code', 'OFFLINE')
              .having((e) => e.message, 'message', error.toString()),
        ),
      );
    },
  );

  test('unclassified exceptions retain the existing normalization', () async {
    final client = ApiClient.withTransport(
      networkClient: _AlternateClient(
        (_) async => throw Exception('unexpected'),
      ),
      responseCache: _ResponseCache(),
    );
    await expectLater(
      client.get('/error'),
      throwsA(
        isA<NetworkException>().having(
          (e) => e.message,
          'message',
          contains('unexpected'),
        ),
      ),
    );
  });

  test('programming errors from an adapter are not hidden', () async {
    final error = StateError('broken adapter');
    final client = ApiClient.withTransport(
      networkClient: _AlternateClient((_) async => throw error),
      responseCache: _ResponseCache(),
    );
    await expectLater(client.get('/error'), throwsA(same(error)));
  });

  test(
    'provider replacement reuses auth datasource and its logout cache port',
    () async {
      final tokens = InMemoryTokenStore();
      final storage = InMemoryStorage()..values['theme_mode'] = 'dark';
      final cache = _ResponseCache();
      var logoutSawClearedLocalState = false;
      final transport = _AlternateClient((request) async {
        if (request.path == ApiEndpoints.login) {
          return const NetworkResponse<dynamic>(
            statusCode: 200,
            data: {
              'token': 'alternate-access',
              'refresh_token': 'alternate-refresh',
              'user': {
                'id': '1',
                'email': 'user@reserved.test',
                'name': 'User',
              },
            },
          );
        }
        if (request.path == ApiEndpoints.logout) {
          logoutSawClearedLocalState =
              tokens.accessToken == null &&
              tokens.refreshToken == null &&
              cache.bodies.isEmpty;
          return const NetworkResponse<dynamic>(statusCode: 204, data: null);
        }
        throw StateError('Unexpected request ${request.path}');
      });
      final facade = ApiClient.withTransport(
        networkClient: transport,
        responseCache: cache,
      );
      final container = app.createAppContainer(
        overrides: [
          core.apiClientProvider.overrideWithValue(facade),
          core.keyValueStoreProvider.overrideWithValue(storage),
          core.tokenStoreProvider.overrideWithValue(tokens),
          core.storageServiceProvider.overrideWith(
            (_) => throw StateError('No default storage in this network graph'),
          ),
          core.secureStorageServiceProvider.overrideWith(
            (_) => throw StateError('No default secure storage in this graph'),
          ),
        ],
      );
      addTearDown(container.dispose);
      expect(container.read(core.networkClientProvider), same(facade));
      expect(
        container.read(authRemoteDataSourceProvider),
        isA<AuthRemoteDataSourceImpl>(),
      );
      final repository = container.read(authRepositoryProvider);
      final result = await repository.login('user@reserved.test', 'password');
      expect(result.isSuccess, isTrue, reason: '$result');
      expect(result.dataOrNull?.id, '1');
      expect(tokens.accessToken, 'alternate-access');
      expect(transport.requests.single.method, NetworkMethod.post);
      expect(transport.requests.single.body, {
        'email': 'user@reserved.test',
        'password': 'password',
      });
      cache.bodies['private'] = {'owner': 'first session'};
      final clearsBeforeLogout = cache.clears;

      expect((await repository.logout()).isSuccess, isTrue);
      expect(logoutSawClearedLocalState, isTrue);
      expect(cache.clears, clearsBeforeLogout + 1);
      expect(cache.bodies, isEmpty);
      expect(storage.values, {'theme_mode': 'dark'});
      expect(transport.requests.last.body, {
        'refresh_token': 'alternate-refresh',
      });
      expect(transport.requests.last.headers, {
        'Authorization': 'Bearer alternate-access',
      });
    },
  );
}
