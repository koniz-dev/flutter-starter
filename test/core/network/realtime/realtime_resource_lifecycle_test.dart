import 'dart:async';
import 'dart:io';

import 'package:flutter_starter/core/network/realtime/raw_websocket_client.dart';
import 'package:flutter_starter/core/network/ssl_pinning.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class _Channel extends Mock implements WebSocketChannel {}

class _Sink extends Mock implements WebSocketSink {}

class _HttpClient extends Mock implements HttpClient {}

class _Pins extends SslPinning {
  const _Pins(this.makeClient)
    : super(enabled: true, fingerprints: const ['test-pin']);

  final HttpClient Function() makeClient;

  @override
  HttpClient createHttpClient({bool requireHttps = false}) => makeClient();
}

// Closing the sink starts a close handshake. Incoming events can still arrive
// until the peer acknowledges it; disconnect must detach the listener itself.
class _Peer {
  _Peer() {
    when(() => channel.ready).thenAnswer((_) => ready.future);
    when(() => channel.stream).thenAnswer((_) => incoming.stream);
    when(() => channel.sink).thenReturn(sink);
    when(() => channel.closeCode).thenReturn(1000);
    when(sink.close).thenAnswer((_) async => sinkCloses++);
    incoming.onCancel = () => cancellations++;
  }

  final channel = _Channel();
  final sink = _Sink();
  final ready = Completer<void>();
  final incoming = StreamController<dynamic>.broadcast(sync: true);
  int cancellations = 0;
  int sinkCloses = 0;
}

void main() {
  late List<_Peer> peers;
  late List<_HttpClient> transports;
  late RawWebSocketClientImpl client;
  late List<dynamic> messages;
  late List<Object> errors;
  late StreamSubscription<dynamic> subscription;

  setUp(() {
    peers = [];
    transports = [];
    client = RawWebSocketClientImpl(
      sslPinning: _Pins(() {
        final transport = _HttpClient();
        transports.add(transport);
        return transport;
      }),
      connectChannel: (_, transport) {
        expect(transport, same(transports.last));
        final peer = _Peer();
        peers.add(peer);
        return peer.channel;
      },
    );
    messages = [];
    errors = [];
    subscription = client.stream.listen(messages.add, onError: errors.add);
  });

  tearDown(() async {
    client.disconnect();
    for (final peer in peers) {
      if (!peer.ready.isCompleted) peer.ready.complete();
      await peer.incoming.close();
    }
    await subscription.cancel();
  });

  Future<void> openNext() async {
    final connecting = client.connect('wss://example.invalid/socket');
    peers.last.ready.complete();
    await connecting;
  }

  test(
    'disconnect detaches incoming events and closes owned transport once',
    () async {
      await openNext();
      peers.single.incoming.add('current');
      await pumpEventQueue();
      client
        ..disconnect()
        ..disconnect();
      peers.single.incoming
        ..add('retired')
        ..addError(StateError('retired error'));
      await peers.single.incoming.close();
      await pumpEventQueue();

      expect(messages, ['current']);
      expect(errors, isEmpty);
      expect(peers.single.cancellations, 1);
      expect(peers.single.sinkCloses, 1);
      verify(() => transports.single.close(force: true)).called(1);
    },
  );

  test(
    'reconnect accepts only the current peer and keeps its transport open',
    () async {
      await openNext();
      final retired = peers.single;
      await openNext();
      retired.incoming
        ..add('old-context')
        ..addError(StateError('old-context error'));
      peers.last.incoming.add('new-context');
      await retired.incoming.close();
      await pumpEventQueue();

      expect(messages, ['new-context']);
      expect(errors, isEmpty);
      expect(client.isConnected, isTrue);
      expect(retired.cancellations, 1);
      verify(() => transports.first.close(force: true)).called(1);
      verifyNever(() => transports.last.close(force: true));
    },
  );

  for (final remoteError in [false, true]) {
    test(
      'remote ${remoteError ? 'error' : 'close'} retires owned resources',
      () async {
        await openNext();
        if (remoteError) {
          peers.single.incoming.addError(StateError('connection lost'));
        } else {
          await peers.single.incoming.close();
        }
        await pumpEventQueue();
        expect(errors, hasLength(1));
        expect(client.isConnected, isFalse);
        expect(peers.single.cancellations, 1);
        verify(() => transports.single.close(force: true)).called(1);
        client.disconnect();
        verifyNoMoreInteractions(transports.single);
      },
    );
  }

  test('failed handshake releases its transport', () async {
    final connecting = client.connect('wss://example.invalid/socket');
    final rejected = expectLater(
      connecting,
      throwsA(isA<WebSocketChannelException>()),
    );
    peers.single.ready.completeError(WebSocketChannelException('denied'));
    await rejected;
    expect(client.isConnected, isFalse);
    verify(() => transports.single.close(force: true)).called(1);
    expect(errors, isEmpty);
  });

  test(
    'cancelled and superseded handshakes cannot close a newer transport',
    () async {
      final first = client.connect('wss://example.invalid/first');
      final cancelled = expectLater(
        first,
        throwsA(isA<WebSocketChannelException>()),
      );
      client.disconnect();
      verify(() => transports.first.close(force: true)).called(1);
      final second = client.connect('wss://example.invalid/second');
      final superseded = expectLater(
        second,
        throwsA(isA<WebSocketChannelException>()),
      );
      await openNext();
      peers[0].ready.complete();
      peers[1].ready.complete();
      await Future.wait([cancelled, superseded]);

      expect(client.isConnected, isTrue);
      verifyNoMoreInteractions(transports.first);
      verify(() => transports[1].close(force: true)).called(1);
      verifyNever(() => transports.last.close(force: true));
      expect(errors, isEmpty);
    },
  );

  test('timeout releases transport even when ready completes later', () async {
    final peer = _Peer();
    peers.add(peer);
    final transport = _HttpClient();
    final timed = RawWebSocketClientImpl(
      connectTimeout: const Duration(milliseconds: 10),
      sslPinning: _Pins(() => transport),
      connectChannel: (_, _) => peer.channel,
    );
    await expectLater(
      timed.connect('wss://example.invalid/socket'),
      throwsA(isA<TimeoutException>()),
    );
    verify(() => transport.close(force: true)).called(1);
    peer.ready.complete();
    await pumpEventQueue();
    timed.disconnect();
    expect(timed.isConnected, isFalse);
    verifyNoMoreInteractions(transport);
  });

  test('synchronous connector failure releases its owned transport', () async {
    final transport = _HttpClient();
    final failing = RawWebSocketClientImpl(
      sslPinning: _Pins(() => transport),
      connectChannel: (_, _) => throw StateError('connector failed'),
    );
    await expectLater(
      failing.connect('wss://example.invalid/socket'),
      throwsStateError,
    );
    verify(() => transport.close(force: true)).called(1);
    expect(failing.isConnected, isFalse);
  });
}
