import 'dart:async';
import 'dart:io';

import 'package:flutter_starter/core/network/realtime/raw_websocket_client.dart';
import 'package:flutter_starter/core/network/ssl_pinning.dart';
import 'package:flutter_starter/core/performance/i_performance_service.dart';
import 'package:flutter_starter/core/performance/performance_screen_mixin.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class Channel extends Mock implements WebSocketChannel {}
class Sink extends Mock implements WebSocketSink {}
class Client extends Mock implements HttpClient {}
class Service extends Mock implements IPerformanceService {}
class Trace extends Mock implements IPerformanceTrace {}

class Pins extends SslPinning {
  const Pins(this.client) : super(enabled: true, fingerprints: const ['pin']);
  final HttpClient client;
  @override
  HttpClient createHttpClient({bool requireHttps = false}) => client;
}

void main() {
  test('realtime disconnect suppresses late data from the closed channel', () async {
    final incoming = StreamController<dynamic>();
    final channel = Channel();
    final sink = Sink();
    when(() => channel.ready).thenAnswer((_) async {});
    when(() => channel.stream).thenAnswer((_) => incoming.stream);
    when(() => channel.sink).thenReturn(sink);
    when(() => sink.close()).thenAnswer((_) async {});
    final client = RawWebSocketClientImpl(
      sslPinning: const SslPinning(enabled: false, fingerprints: []),
      connectChannel: (_, __) => channel,
    );
    final seen = <dynamic>[];
    final subscription = client.stream.listen(seen.add);
    await client.connect('ws://example.invalid/old');
    client.disconnect();
    incoming.add('old-context-message');
    await pumpEventQueue();
    await incoming.close();
    await subscription.cancel();
    expect(seen, isEmpty);
  });

  test('realtime disconnect closes its owned pinned HTTP client', () async {
    final incoming = StreamController<dynamic>();
    final channel = Channel();
    final sink = Sink();
    final http = Client();
    when(() => channel.ready).thenAnswer((_) async {});
    when(() => channel.stream).thenAnswer((_) => incoming.stream);
    when(() => channel.sink).thenReturn(sink);
    when(() => sink.close()).thenAnswer((_) async {});
    final client = RawWebSocketClientImpl(
      sslPinning: Pins(http),
      connectChannel: (_, transport) {
        expect(transport, same(http));
        return channel;
      },
    );
    await client.connect('wss://example.invalid/socket');
    client.disconnect();
    await incoming.close();
    verify(() => http.close(force: true)).called(1);
  });

  testWidgets('screen wrapper follows a replacement screen in the same element', (tester) async {
    final service = Service();
    final traces = <Trace>[];
    final names = <String>[];
    when(() => service.isEnabled).thenReturn(true);
    when(() => service.startScreenTrace(any())).thenAnswer((call) {
      names.add(call.positionalArguments.first as String);
      final trace = Trace();
      traces.add(trace);
      return trace;
    });
    Future<void> show(String name) => tester.pumpWidget(
      MaterialApp(home: PerformanceScreenWrapper(
        screenName: name,
        performanceService: service,
        child: Text(name),
      )),
    );
    await show('catalog');
    await show('checkout');
    await tester.pumpWidget(const SizedBox.shrink());
    expect(names, ['catalog', 'checkout']);
    for (final trace in traces) {
      verify(() => trace.stopSync()).called(1);
    }
  });
}
