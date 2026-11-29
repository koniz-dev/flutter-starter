import 'package:flutter_starter/core/performance/i_performance_service.dart';
import 'package:flutter_starter/core/performance/performance_attributes.dart';
import 'package:flutter_starter/core/performance/performance_screen_mixin.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

class MockPerformanceService extends Mock implements IPerformanceService {}

class MockPerformanceTrace extends Mock implements IPerformanceTrace {}

void main() {
  group('PerformanceScreenMixin', () {
    late MockPerformanceService mockPerformanceService;
    late MockPerformanceTrace mockTrace;

    setUp(() {
      mockPerformanceService = MockPerformanceService();
      mockTrace = MockPerformanceTrace();

      when(() => mockPerformanceService.isEnabled).thenReturn(true);
      when(
        () => mockPerformanceService.startScreenTrace(any()),
      ).thenReturn(mockTrace);
      when(() => mockTrace.putAttribute(any(), any())).thenReturn(null);
      when(() => mockTrace.putMetric(any(), any())).thenReturn(null);
      when(() => mockTrace.startSync()).thenReturn(null);
      when(() => mockTrace.stopSync()).thenReturn(null);
    });

    testWidgets('should start screen trace on init', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: _TestScreenWithMixin(
            performanceService: mockPerformanceService,
          ),
        ),
      );

      verify(
        () => mockPerformanceService.startScreenTrace('test_screen_with_mixin'),
      ).called(1);
      verify(
        () => mockTrace.putAttribute(
          PerformanceAttributes.screenName,
          'test_screen_with_mixin',
        ),
      ).called(1);
      verify(() => mockTrace.startSync()).called(1);
    });

    testWidgets('should stop screen trace on dispose', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: _TestScreenWithMixin(
            performanceService: mockPerformanceService,
          ),
        ),
      );

      await tester.pumpWidget(const SizedBox.shrink());

      verify(
        () => mockTrace.putMetric(PerformanceMetrics.success, 1),
      ).called(1);
      verify(() => mockTrace.stopSync()).called(1);
    });

    testWidgets('records the milliseconds elapsed since the trace started '
        '', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: _TestScreenWithMixin(
            performanceService: mockPerformanceService,
          ),
        ),
      );

      final state = tester.state<_TestScreenWithMixinState>(
        find.byType(_TestScreenWithMixin),
      );
      state.now = state.now.add(const Duration(milliseconds: 750));
      state.markScreenLoaded();

      verify(
        () => mockTrace.putMetric(PerformanceMetrics.screenLoadTime, 750),
      ).called(1);
      verifyNever(
        () => mockTrace.putMetric(PerformanceMetrics.screenLoadTime, 1),
      );
    });

    testWidgets('a second screen measures its own load time', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: _TestScreenWithMixin(
            performanceService: mockPerformanceService,
          ),
        ),
      );

      final state = tester.state<_TestScreenWithMixinState>(
        find.byType(_TestScreenWithMixin),
      );
      state.now = state.now.add(const Duration(milliseconds: 42));
      state.markScreenLoaded();

      verify(
        () => mockTrace.putMetric(PerformanceMetrics.screenLoadTime, 42),
      ).called(1);
    });

    testWidgets('should record custom metric', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: _TestScreenWithMixin(
            performanceService: mockPerformanceService,
          ),
        ),
      );

      tester
          .state<_TestScreenWithMixinState>(find.byType(_TestScreenWithMixin))
          .recordScreenMetric('custom_metric', 42);

      verify(() => mockTrace.putMetric('custom_metric', 42)).called(1);
    });

    testWidgets('should record custom attribute', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: _TestScreenWithMixin(
            performanceService: mockPerformanceService,
          ),
        ),
      );

      tester
          .state<_TestScreenWithMixinState>(find.byType(_TestScreenWithMixin))
          .recordScreenAttribute('custom_attr', 'value');

      verify(() => mockTrace.putAttribute('custom_attr', 'value')).called(1);
    });

    testWidgets('should not start trace when service is disabled', (
      tester,
    ) async {
      when(() => mockPerformanceService.isEnabled).thenReturn(false);

      await tester.pumpWidget(
        MaterialApp(
          home: _TestScreenWithMixin(
            performanceService: mockPerformanceService,
          ),
        ),
      );

      verifyNever(() => mockPerformanceService.startScreenTrace(any()));
    });

    testWidgets('should use custom screen name', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: _TestScreenWithCustomName(
            performanceService: mockPerformanceService,
          ),
        ),
      );

      verify(
        () => mockPerformanceService.startScreenTrace('custom_screen'),
      ).called(1);
    });
  });

  group('PerformanceScreenWrapper', () {
    late MockPerformanceService mockPerformanceService;
    late MockPerformanceTrace mockTrace;

    setUp(() {
      mockPerformanceService = MockPerformanceService();
      mockTrace = MockPerformanceTrace();

      when(() => mockPerformanceService.isEnabled).thenReturn(true);
      when(
        () => mockPerformanceService.startScreenTrace(any()),
      ).thenReturn(mockTrace);
      when(() => mockTrace.putAttribute(any(), any())).thenReturn(null);
      when(() => mockTrace.putMetric(any(), any())).thenReturn(null);
      when(() => mockTrace.startSync()).thenReturn(null);
      when(() => mockTrace.stopSync()).thenReturn(null);
    });

    testWidgets('should wrap child widget', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: PerformanceScreenWrapper(
            screenName: 'test_screen',
            performanceService: mockPerformanceService,
            child: const Text('Test Content'),
          ),
        ),
      );

      expect(find.text('Test Content'), findsOneWidget);
      verify(
        () => mockPerformanceService.startScreenTrace('test_screen'),
      ).called(1);
    });

    testWidgets('should stop trace on dispose', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: PerformanceScreenWrapper(
            screenName: 'test_screen',
            performanceService: mockPerformanceService,
            child: const Text('Test'),
          ),
        ),
      );

      await tester.pumpWidget(const SizedBox.shrink());

      verify(
        () => mockTrace.putMetric(PerformanceMetrics.success, 1),
      ).called(1);
      verify(() => mockTrace.stopSync()).called(1);
    });

    testWidgets('should not start trace when service is disabled', (
      tester,
    ) async {
      when(() => mockPerformanceService.isEnabled).thenReturn(false);

      await tester.pumpWidget(
        MaterialApp(
          home: PerformanceScreenWrapper(
            screenName: 'test_screen',
            performanceService: mockPerformanceService,
            child: const Text('Test'),
          ),
        ),
      );

      verifyNever(() => mockPerformanceService.startScreenTrace(any()));
    });

    testWidgets('the documented setter wiring actually starts a trace', (
      tester,
    ) async {
      // The mixin used to start the trace from its own initState, before a
      // subclass following the documented example could supply the service,
      // so `performanceService = ...` in initState was inert and nothing was
      // ever traced - silently. The trace now starts on the first
      // didChangeDependencies, which runs after every initState.
      when(() => mockPerformanceService.isEnabled).thenReturn(true);
      when(
        () => mockPerformanceService.startScreenTrace(any()),
      ).thenReturn(mockTrace);

      await tester.pumpWidget(
        MaterialApp(
          home: _TestScreenWiredFromInitState(
            performanceService: mockPerformanceService,
          ),
        ),
      );

      verify(
        () => mockPerformanceService.startScreenTrace('setter_wired_screen'),
      ).called(1);
      verify(
        () => mockTrace.putAttribute(
          PerformanceAttributes.screenName,
          'setter_wired_screen',
        ),
      ).called(1);
      verify(() => mockTrace.startSync()).called(1);

      await tester.pumpWidget(const SizedBox.shrink());
      verify(() => mockTrace.stopSync()).called(1);
    });

    testWidgets('the trace starts exactly once across rebuilds', (
      tester,
    ) async {
      when(() => mockPerformanceService.isEnabled).thenReturn(true);
      when(
        () => mockPerformanceService.startScreenTrace(any()),
      ).thenReturn(mockTrace);

      await tester.pumpWidget(
        MaterialApp(
          home: _TestScreenWiredFromInitState(
            performanceService: mockPerformanceService,
          ),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: _TestScreenWiredFromInitState(
            performanceService: mockPerformanceService,
          ),
        ),
      );

      verify(() => mockPerformanceService.startScreenTrace(any())).called(1);
    });
  });
}

/// Supplies the service the way the mixin's own setter documents: assigned
/// from the subclass's initState, after `super.initState()`.
class _TestScreenWiredFromInitState extends StatefulWidget {
  const _TestScreenWiredFromInitState({required this.performanceService});

  final IPerformanceService performanceService;

  @override
  State<_TestScreenWiredFromInitState> createState() =>
      _TestScreenWiredFromInitStateState();
}

class _TestScreenWiredFromInitStateState
    extends State<_TestScreenWiredFromInitState>
    with PerformanceScreenMixin {
  @override
  String get screenName => 'setter_wired_screen';

  @override
  void initState() {
    super.initState();
    performanceService = widget.performanceService;
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Text('Setter wired'));
  }
}

class _TestScreenWithMixin extends StatefulWidget {
  const _TestScreenWithMixin({required this.performanceService});

  final IPerformanceService? performanceService;

  @override
  State<_TestScreenWithMixin> createState() => _TestScreenWithMixinState();
}

class _TestScreenWithMixinState extends State<_TestScreenWithMixin>
    with PerformanceScreenMixin {
  /// The injected clock's current time; a test advances it.
  DateTime now = DateTime.utc(2026);

  @override
  String get screenName => 'test_screen_with_mixin';

  @override
  DateTime Function() get performanceClock =>
      () => now;

  @override
  IPerformanceService? get performanceService => widget.performanceService;

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Text('Test Screen'));
  }
}

class _TestScreenWithCustomName extends StatefulWidget {
  const _TestScreenWithCustomName({required this.performanceService});

  final IPerformanceService? performanceService;

  @override
  State<_TestScreenWithCustomName> createState() =>
      _TestScreenWithCustomNameState();
}

class _TestScreenWithCustomNameState extends State<_TestScreenWithCustomName>
    with PerformanceScreenMixin {
  @override
  String get screenName => 'custom_screen';

  @override
  IPerformanceService? get performanceService => widget.performanceService;

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Text('Custom Screen'));
  }
}
