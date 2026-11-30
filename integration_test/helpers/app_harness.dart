import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/foundation.dart' show FlutterExceptionHandler;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter/main.dart' as app;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Owns a real app container across persisted boot boundaries.
///
/// A restart unmounts the app, disposes all providers, reloads native
/// preferences and runs production bootstrap again. The native process stays
/// alive so Patrol can continue driving the next boot.
class AppHarness {
  /// Uses production composition by default; host tests can record containers.
  AppHarness({ProviderContainer Function()? createContainer})
    : _createContainer = createContainer ?? app.createAppContainer;

  final ProviderContainer Function() _createContainer;
  final FlutterExceptionHandler? _flutterError = FlutterError.onError;
  final bool Function(Object, StackTrace)? _platformError =
      PlatformDispatcher.instance.onError;
  ProviderContainer? _container;
  bool _ownsErrorHandlers = false;

  /// The current boot's container, for host lifecycle assertions.
  ProviderContainer get container =>
      _container ?? (throw StateError('The app has not booted'));

  /// Boots with real storage/session initialization and renders a frame.
  Future<void> boot(WidgetTester tester) async {
    if (_container != null) throw StateError('Stop the previous boot first');
    _ownsErrorHandlers = true;
    try {
      await tester.runAsync(() async {
        await app
            .bootstrap(createContainer: () => _container = _createContainer())
            .timeout(const Duration(seconds: 30));
      });
    } finally {
      // Keep the runner's error reporting authoritative during actions.
      _restoreTestHandlers();
    }
    await tester.pump();
  }

  /// Rebuilds all app state from persisted storage rather than cached widgets.
  Future<void> restart(WidgetTester tester) async {
    await stop(tester);
    await tester.runAsync(() async {
      await (await SharedPreferences.getInstance()).reload();
    });
    await boot(tester);
  }

  /// Unmounts widgets before disposing the container they read.
  Future<void> stop(WidgetTester tester) async {
    final old = _container;
    if (old == null) return;
    await tester.pumpWidget(const SizedBox.shrink());
    _container = null;
    _restoreTestHandlers();
    old.dispose();
  }

  void _restoreTestHandlers() {
    if (!_ownsErrorHandlers) return;
    _ownsErrorHandlers = false;
    FlutterError.onError = _flutterError;
    PlatformDispatcher.instance.onError = _platformError;
    app.debugForgetUncaughtErrorHandlers();
  }
}
