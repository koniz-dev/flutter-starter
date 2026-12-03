import 'package:flutter_starter/core/performance/i_performance_service.dart';
import 'package:flutter_starter/core/performance/performance_attributes.dart';
import 'package:material_ui/material_ui.dart';

/// Mixin for automatic screen performance monitoring
///
/// This mixin can be used with StatefulWidget to automatically track
/// screen load times and rendering performance.
///
/// ## Supplying the service
///
/// The mixin traces nothing unless it can reach an [IPerformanceService].
/// Two wirings work, and both are shown below. The trace starts on the first
/// [didChangeDependencies], not in [initState], precisely so that a service
/// assigned from a subclass's `initState` (after `super.initState()`) is
/// already in place by the time the trace starts.
///
/// Override the getter - preferred, and the only one that works when the
/// service comes from a provider:
///
/// ```dart
/// class _MyScreenState extends ConsumerState<MyScreen>
///     with PerformanceScreenMixin {
///   @override
///   String get screenName => 'my_screen';
///
///   @override
///   IPerformanceService? get performanceService =>
///       ref.read(performanceServiceProvider);
/// }
/// ```
///
/// Or assign the setter from `initState`:
///
/// ```dart
/// class _MyScreenState extends State<MyScreen> with PerformanceScreenMixin {
///   @override
///   String get screenName => 'my_screen';
///
///   @override
///   void initState() {
///     super.initState();
///     performanceService = myPerformanceService;
///   }
/// }
/// ```
///
/// A subclass that overrides neither traces nothing. That is intentional:
/// the default is a silent no-op rather than a hard dependency.
mixin PerformanceScreenMixin<T extends StatefulWidget> on State<T> {
  IPerformanceTrace? _screenTrace;
  IPerformanceService? _performanceService;

  /// When the screen trace started, read from [performanceClock].
  DateTime? _traceStartedAt;

  /// The clock screen load time is measured with.
  ///
  /// Override it to inject a controllable clock in tests.
  DateTime Function() get performanceClock => DateTime.now;

  /// The name of the screen for performance tracking
  ///
  /// Required, and spelled out rather than derived from
  /// `widget.runtimeType`: the release builds in
  /// `docs/guides/security/implementation.md` pass `--obfuscate`, which
  /// reduces type names to minified tokens, so every screen would be traced
  /// under a meaningless and build-dependent name.
  String get screenName;

  /// The route name of the screen (optional)
  /// Override this to provide a custom route name
  String? get screenRoute => null;

  /// Get the performance service instance
  /// Override this if you need to provide a custom service
  IPerformanceService? get performanceService => _performanceService;

  /// Set the performance service instance
  /// This is typically called from the widget's build method or initState
  set performanceService(IPerformanceService? service) {
    _performanceService = service;
  }

  /// Whether the one-shot trace start has already been attempted.
  bool _traceStartAttempted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Deliberately not initState: a subclass assigning `performanceService`
    // from its own initState runs after `super.initState()`, so a trace
    // started there would always see a null service. didChangeDependencies
    // runs after every initState and before the first build.
    if (!_traceStartAttempted) {
      _traceStartAttempted = true;
      _startScreenTrace();
    }
  }

  @override
  void dispose() {
    _stopScreenTrace();
    super.dispose();
  }

  /// Start tracking screen performance
  void _startScreenTrace() {
    final service = performanceService;
    if (service == null || !service.isEnabled) {
      return;
    }

    _screenTrace = service.startScreenTrace(screenName);
    if (_screenTrace != null) {
      _screenTrace!.putAttribute(PerformanceAttributes.screenName, screenName);
      if (screenRoute != null) {
        _screenTrace!.putAttribute(
          PerformanceAttributes.screenRoute,
          screenRoute!,
        );
      }
      _screenTrace!.startSync();
      _traceStartedAt = performanceClock();
    }
  }

  /// Stop tracking screen performance
  void _stopScreenTrace() {
    if (_screenTrace != null) {
      _screenTrace!.putMetric(PerformanceMetrics.success, 1);
      _screenTrace!.stopSync();
      _screenTrace = null;
    }
  }

  /// Mark screen as loaded (call this when screen data is ready)
  ///
  /// Records `screen_load_time` as the milliseconds since the trace started.
  /// It used to record the constant 1 whatever the screen took, so every
  /// screen read as loading in 1 ms.
  void markScreenLoaded() {
    final startedAt = _traceStartedAt;
    if (_screenTrace != null && startedAt != null) {
      _screenTrace!.putMetric(
        PerformanceMetrics.screenLoadTime,
        performanceClock().difference(startedAt).inMilliseconds,
      );
    }
  }

  /// Record a custom metric for the screen
  void recordScreenMetric(String metricName, int value) {
    if (_screenTrace != null) {
      _screenTrace!.putMetric(metricName, value);
    }
  }

  /// Record a custom attribute for the screen
  void recordScreenAttribute(String name, String value) {
    if (_screenTrace != null) {
      _screenTrace!.putAttribute(name, value);
    }
  }
}

/// Widget wrapper for automatic screen performance monitoring
///
/// This widget automatically tracks screen load times without requiring
/// mixins or manual trace management.
/// Updating the screen name, route or service on the same element ends its
/// current trace and starts one for the new inputs. Child-only rebuilds keep
/// the current trace; a null or disabled service leaves tracing off.
///
/// Usage:
/// ```dart
/// PerformanceScreenWrapper(
///   screenName: 'home',
///   performanceService: performanceService,
///   child: HomeScreen(),
/// )
/// ```
class PerformanceScreenWrapper extends StatefulWidget {
  /// Creates a [PerformanceScreenWrapper] with the given [screenName] and
  /// [child]
  const PerformanceScreenWrapper({
    required this.screenName,
    required this.child,
    this.performanceService,
    this.screenRoute,
    super.key,
  });

  /// The name of the screen for performance tracking
  final String screenName;

  /// The route name of the screen (optional)
  final String? screenRoute;

  /// The child widget to wrap
  final Widget child;

  /// Optional performance service (if not provided, will use NoOp)
  final IPerformanceService? performanceService;

  @override
  State<PerformanceScreenWrapper> createState() =>
      _PerformanceScreenWrapperState();
}

class _PerformanceScreenWrapperState extends State<PerformanceScreenWrapper> {
  IPerformanceTrace? _screenTrace;
  late IPerformanceService _performanceService;

  @override
  void initState() {
    super.initState();
    _performanceService =
        widget.performanceService ?? _NoOpPerformanceServiceInline();
    _startScreenTrace();
  }

  @override
  void didUpdateWidget(PerformanceScreenWrapper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.screenName == widget.screenName &&
        oldWidget.screenRoute == widget.screenRoute &&
        identical(oldWidget.performanceService, widget.performanceService)) {
      return;
    }
    _stopScreenTrace();
    _performanceService =
        widget.performanceService ?? _NoOpPerformanceServiceInline();
    _startScreenTrace();
  }

  @override
  void dispose() {
    _stopScreenTrace();
    super.dispose();
  }

  void _startScreenTrace() {
    if (!_performanceService.isEnabled) {
      return;
    }

    _screenTrace = _performanceService.startScreenTrace(widget.screenName);
    if (_screenTrace != null) {
      _screenTrace!.putAttribute(
        PerformanceAttributes.screenName,
        widget.screenName,
      );
      if (widget.screenRoute != null) {
        _screenTrace!.putAttribute(
          PerformanceAttributes.screenRoute,
          widget.screenRoute!,
        );
      }
      _screenTrace!.startSync();
    }
  }

  void _stopScreenTrace() {
    if (_screenTrace != null) {
      _screenTrace!.putMetric(PerformanceMetrics.success, 1);
      _screenTrace!.stopSync();
      _screenTrace = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}

/// Private inline NoOp fallback (avoids circular import)
class _NoOpPerformanceServiceInline implements IPerformanceService {
  @override
  bool get isEnabled => false;
  @override
  IPerformanceTrace? startTrace(String name) => null;
  @override
  Future<T> measureOperation<T>({
    required String name,
    required Future<T> Function() operation,
    Map<String, String>? attributes,
  }) => operation();
  @override
  T measureSyncOperation<T>({
    required String name,
    required T Function() operation,
    Map<String, String>? attributes,
  }) => operation();
  @override
  T measureSyncComputation<T>({
    required String operationName,
    required T Function() computation,
    Map<String, String>? attributes,
  }) => computation();
  @override
  IPerformanceTrace? startHttpTrace(String method, String path) => null;
  @override
  IPerformanceTrace? startScreenTrace(String screenName) => null;
}
