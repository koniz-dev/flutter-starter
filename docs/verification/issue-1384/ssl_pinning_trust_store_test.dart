// Pinning must not lean on the platform trust store. A self-signed
// certificate is refused by the system roots anyway, so it cannot tell
// pinning apart from ordinary chain validation. These tests serve a leaf
// signed by a throwaway CA that the process trusts, the position a publicly
// trusted, MDM-installed or rogue CA would be in, and check that the pinned
// transports still refuse it when its fingerprint is not pinned.

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_starter/core/network/ssl_pinning.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group(
    'a certificate that chains to a trusted CA',
    () {
      late Directory dir;
      late HttpServer server;
      late String leafFingerprint;
      const host = '127.0.0.1';

      void openssl(List<String> args) {
        final result = Process.runSync('openssl', args);
        expect(result.exitCode, 0, reason: '${result.stderr}');
      }

      setUpAll(() async {
        HttpOverrides.global = null;
        dir = Directory.systemTemp.createTempSync('ssl_trust_store_');
        final p = dir.path;
        // Throwaway CA and a leaf it signs, generated for this run only.
        openssl([
          'req',
          '-x509',
          '-newkey',
          'rsa:2048',
          '-nodes',
          '-days',
          '1',
          '-subj',
          '/CN=Pinning Test CA',
          '-addext',
          'basicConstraints=critical,CA:TRUE',
          '-addext',
          'keyUsage=critical,keyCertSign,cRLSign',
          '-keyout',
          '$p/ca.key',
          '-out',
          '$p/ca.pem',
        ]);
        openssl([
          'req',
          '-newkey',
          'rsa:2048',
          '-nodes',
          '-subj',
          '/CN=$host',
          '-keyout',
          '$p/leaf.key',
          '-out',
          '$p/leaf.csr',
        ]);
        File('$p/leaf.ext').writeAsStringSync(
          'basicConstraints=CA:FALSE\n'
          'keyUsage=critical,digitalSignature,keyEncipherment\n'
          'extendedKeyUsage=serverAuth\n'
          'subjectAltName=IP:$host\n',
        );
        openssl([
          'x509',
          '-req',
          '-in',
          '$p/leaf.csr',
          '-days',
          '1',
          '-CA',
          '$p/ca.pem',
          '-CAkey',
          '$p/ca.key',
          '-CAcreateserial',
          '-extfile',
          '$p/leaf.ext',
          '-out',
          '$p/leaf.pem',
        ]);

        final der = File('$p/leaf.pem')
            .readAsStringSync()
            .split('\n')
            .where((line) => line.isNotEmpty && !line.startsWith('-----'))
            .join();
        leafFingerprint = sha256.convert(base64.decode(der)).toString();

        // Trust the CA process-wide: an unpinned client now accepts the leaf.
        SecurityContext.defaultContext.setTrustedCertificates('$p/ca.pem');

        final context = SecurityContext()
          ..useCertificateChain('$p/leaf.pem')
          ..usePrivateKey('$p/leaf.key');
        server = await HttpServer.bindSecure(host, 0, context)
          ..listen((request) async {
            request.response.write('ok');
            await request.response.close();
          });
      });

      tearDownAll(() async {
        await server.close(force: true);
        dir.deleteSync(recursive: true);
      });

      Uri url() => Uri.parse('https://$host:${server.port}/');

      Future<int> get(HttpClient client) async {
        try {
          final request = await client.getUrl(url());
          final response = await request.close();
          await response.drain<void>();
          return response.statusCode;
        } finally {
          client.close(force: true);
        }
      }

      final unpinned = SslPinning(enabled: true, fingerprints: ['0' * 64]);

      test(
        'an unpinned client accepts it, so the CA really is trusted',
        () async {
          expect(await get(HttpClient()), 200);
        },
      );

      test('without pinning, secureConnect accepts it', () async {
        const pinning = SslPinning(enabled: false, fingerprints: []);
        final task = await pinning.secureConnect(host, server.port);
        final socket = await task.socket as SecureSocket;
        addTearDown(socket.destroy);
        expect(
          sha256.convert(socket.peerCertificate!.der).toString(),
          leafFingerprint,
        );
      });

      test('the pinned client refuses it when it is not pinned', () async {
        await expectLater(
          get(unpinned.createHttpClient()!),
          throwsA(isA<HandshakeException>()),
        );
      });

      test('the release client refuses it when it is not pinned', () async {
        await expectLater(
          get(unpinned.createHttpClient(requireHttps: true)!),
          throwsA(isA<HandshakeException>()),
        );
      });

      test('secureConnect refuses it when it is not pinned', () async {
        await expectLater(
          unpinned.secureConnect(host, server.port).then((t) => t.socket),
          throwsA(isA<HandshakeException>()),
        );
      });

      test('both pinned paths accept it once it is pinned', () async {
        final pinned = SslPinning(
          enabled: true,
          fingerprints: [leafFingerprint],
        );
        expect(await get(pinned.createHttpClient()!), 200);
        expect(await get(pinned.createHttpClient(requireHttps: true)!), 200);
      });
    },
    skip: Process.runSync('which', ['openssl']).exitCode == 0
        ? false
        : 'openssl is not installed',
  );
}
