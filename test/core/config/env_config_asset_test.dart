// EnvConfig.load() used to request `.env` from the asset bundle on every
// start, although `.env` is deliberately not an asset. On web an asset is an
// HTTP fetch, so every page load paid a round trip and logged
// `failed to fetch "assets/.env" ... 404`. It now reads the asset manifest
// first and requests `.env` only when it is declared.

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_starter/core/config/env_config.dart';
import 'package:flutter_test/flutter_test.dart';

const String _assetChannel = 'flutter/assets';

/// Serves an asset manifest listing [assets], and `.env` with [env]; records
/// every key requested.
List<String> _serve({required List<String> assets, String env = ''}) {
  final requested = <String>[];
  ['AssetManifest.bin', '.env'].forEach(rootBundle.evict);
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMessageHandler(_assetChannel, (message) async {
        final key = utf8.decode(message!.buffer.asUint8List());
        requested.add(key);
        if (key == 'AssetManifest.bin') {
          return const StandardMessageCodec().encodeMessage(<String, Object>{
            for (final asset in assets) asset: <Object>[],
          });
        }
        if (key == '.env' && assets.contains('.env')) {
          return ByteData.view(Uint8List.fromList(utf8.encode(env)).buffer);
        }
        return null;
      });
  return requested;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler(_assetChannel, null);
  });

  test('an undeclared .env is never requested', () async {
    final requested = _serve(assets: ['.env.example']);

    await EnvConfig.load();

    expect(requested, isNot(contains('.env')));
    expect(EnvConfig.isInitialized, isFalse);
  });

  test('a declared .env is still loaded', () async {
    final requested = _serve(
      assets: ['.env.example', '.env'],
      env: 'ASSET_PROBE_KEY=from-asset\n',
    );

    await EnvConfig.load();

    expect(requested, contains('.env'));
    expect(EnvConfig.isInitialized, isTrue);
    expect(EnvConfig.get('ASSET_PROBE_KEY'), 'from-asset');
  });
}
