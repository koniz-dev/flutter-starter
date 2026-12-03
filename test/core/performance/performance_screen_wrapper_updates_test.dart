import 'package:flutter_starter/core/performance/i_performance_service.dart';
import 'package:flutter_starter/core/performance/performance_attributes.dart';
import 'package:flutter_starter/core/performance/performance_screen_mixin.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Trace extends Fake implements IPerformanceTrace {
  _Trace(this.id, this.events);

  final String id;
  final List<String> events;
  final attributes = <String, String>{};
  final metrics = <String, int>{};
  int starts = 0;
  int stops = 0;

  @override
  void startSync() {
    starts++;
    events.add('$id:start');
  }

  @override
  void stopSync() {
    stops++;
    events.add('$id:stop');
  }

  @override
  void putAttribute(String name, String value) => attributes[name] = value;

  @override
  void putMetric(String name, int value) => metrics[name] = value;
}

class _Service extends Fake implements IPerformanceService {
  _Service(this.name, this.events, {this.enabled = true});

  final String name;
  final List<String> events;
  final bool enabled;
  final traces = <_Trace>[];

  @override
  bool get isEnabled => enabled;

  @override
  IPerformanceTrace startScreenTrace(String screenName) {
    final trace = _Trace('$name:$screenName:${traces.length}', events);
    traces.add(trace);
    return trace;
  }
}

Future<void> _show(
  WidgetTester tester, {
  String name = 'catalog',
  String? route,
  IPerformanceService? service,
  String child = 'content',
}) => tester.pumpWidget(
  MaterialApp(
    home: PerformanceScreenWrapper(
      key: const ValueKey('screen-wrapper'),
      screenName: name,
      screenRoute: route,
      performanceService: service,
      child: Text(child),
    ),
  ),
);

void main() {
  testWidgets('a new screen name replaces the trace on the same element', (
    tester,
  ) async {
    final events = <String>[];
    final service = _Service('service', events);
    await _show(tester, service: service, route: '/shop');
    final originalState = tester.state(find.byType(PerformanceScreenWrapper));
    await _show(tester, name: 'checkout', service: service, route: '/shop');

    expect(
      tester.state(find.byType(PerformanceScreenWrapper)),
      same(originalState),
    );
    expect(events, [
      'service:catalog:0:start',
      'service:catalog:0:stop',
      'service:checkout:1:start',
    ]);
    expect(service.traces.last.attributes, {
      PerformanceAttributes.screenName: 'checkout',
      PerformanceAttributes.screenRoute: '/shop',
    });
    await tester.pumpWidget(const SizedBox.shrink());
    for (final trace in service.traces) {
      expect(trace.starts, 1);
      expect(trace.stops, 1);
      expect(trace.metrics[PerformanceMetrics.success], 1);
    }
  });

  for (final route in <String?>['/new', null]) {
    testWidgets('changing route to $route replaces stale route attributes', (
      tester,
    ) async {
      final events = <String>[];
      final service = _Service('service', events);
      await _show(tester, service: service, route: '/original');
      await _show(tester, service: service, route: route);
      expect(service.traces, hasLength(2));
      expect(service.traces.first.stops, 1);
      expect(service.traces.last.attributes, {
        PerformanceAttributes.screenName: 'catalog',
        PerformanceAttributes.screenRoute: ?route,
      });
      expect(events, [
        'service:catalog:0:start',
        'service:catalog:0:stop',
        'service:catalog:1:start',
      ]);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(service.traces.last.stops, 1);
      expect(service.traces.first.stops, 1);
    });
  }

  testWidgets(
    'replacing the service stops the old adapter before starting new',
    (
      tester,
    ) async {
      final events = <String>[];
      final old = _Service('old', events);
      final next = _Service('next', events);
      await _show(tester, service: old, route: '/catalog');
      await _show(tester, service: next, route: '/catalog');
      expect(events, [
        'old:catalog:0:start',
        'old:catalog:0:stop',
        'next:catalog:0:start',
      ]);
      expect(next.traces.single.attributes, {
        PerformanceAttributes.screenName: 'catalog',
        PerformanceAttributes.screenRoute: '/catalog',
      });
      await tester.pumpWidget(const SizedBox.shrink());
      expect(old.traces.single.stops, 1);
      expect(next.traces.single.stops, 1);
    },
  );

  for (final useDisabled in [false, true]) {
    testWidgets(
      '${useDisabled ? 'disabled' : 'null'} to enabled starts tracing',
      (
        tester,
      ) async {
        final events = <String>[];
        final disabled = _Service('disabled', events, enabled: false);
        final enabled = _Service('enabled', events);
        await _show(tester, service: useDisabled ? disabled : null);
        expect(events, isEmpty);
        await _show(tester, service: enabled);
        expect(enabled.traces, hasLength(1));
        expect(enabled.traces.single.starts, 1);
        expect(disabled.traces, isEmpty);
        await tester.pumpWidget(const SizedBox.shrink());
        expect(enabled.traces.single.stops, 1);
      },
    );

    testWidgets(
      'enabled to ${useDisabled ? 'disabled' : 'null'} stops tracing',
      (
        tester,
      ) async {
        final events = <String>[];
        final enabled = _Service('enabled', events);
        final disabled = _Service('disabled', events, enabled: false);
        await _show(tester, service: enabled);
        await _show(tester, service: useDisabled ? disabled : null);
        expect(enabled.traces.single.stops, 1);
        expect(disabled.traces, isEmpty);
        await tester.pumpWidget(const SizedBox.shrink());
        expect(enabled.traces.single.stops, 1);
      },
    );
  }

  testWidgets('a child-only rebuild keeps the active trace until disposal', (
    tester,
  ) async {
    final events = <String>[];
    final service = _Service('service', events);
    await _show(tester, service: service, route: '/catalog', child: 'before');
    await _show(tester, service: service, route: '/catalog', child: 'after');
    expect(find.text('after'), findsOneWidget);
    expect(service.traces, hasLength(1));
    expect(service.traces.single.starts, 1);
    expect(service.traces.single.stops, 0);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(service.traces.single.stops, 1);
    expect(tester.takeException(), isNull);
  });
}
