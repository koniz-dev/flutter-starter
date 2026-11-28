import 'dart:async';

import 'package:flutter_starter/core/storage/migration/migration_executor.dart';
import 'package:material_ui/material_ui.dart';

/// A startup refusal caused by how the app was built - its ENVIRONMENT,
/// BASE_URL or SSL pinning settings - rather than by anything on the device.
///
/// Retrying or reinstalling the same build cannot fix it, so the failure
/// screen says to rebuild with corrected configuration and offers no retry.
class StartupConfigurationError extends StateError {
  /// Creates a [StartupConfigurationError] explaining the refusal.
  StartupConfigurationError(super.message);
}

/// Minimal app shown when startup initialization fails
///
/// Startup runs storage migrations before the first frame. When that throws,
/// the alternative to this screen is no `runApp` call at all: a black window
/// on every launch, with nothing on screen explaining why and no way for the
/// user to retry.
///
/// Deliberately self-contained - no Riverpod scope, no router, no
/// localization. All three are initialized *after* the step that failed, so
/// none of them can be relied on here, which is why the copy is hard-coded
/// English rather than an `AppLocalizations` lookup.
class StartupFailureApp extends StatefulWidget {
  /// Creates a [StartupFailureApp] describing [error]
  ///
  /// [onRetry] is invoked when the user taps Try again; pass null to hide the
  /// button when retrying cannot help.
  const StartupFailureApp({required this.error, this.onRetry, super.key});

  /// The error that stopped startup
  final Object error;

  /// Called when the user asks to retry startup
  final Future<void> Function()? onRetry;

  /// Key on the failure screen body, for tests
  static const bodyKey = ValueKey<String>('startup_failure_body');

  /// Key on the retry action, for tests
  static const retryKey = ValueKey<String>('startup_failure_retry');

  @override
  State<StartupFailureApp> createState() => _StartupFailureAppState();
}

class _StartupFailureAppState extends State<StartupFailureApp> {
  /// A retry is in flight. Try again is disabled meanwhile: a second tap
  /// started a second bootstrap alongside the first.
  bool _retrying = false;

  Future<void> _retry() async {
    setState(() => _retrying = true);
    try {
      await widget.onRetry!();
    } finally {
      // A successful retry replaces this app; a failed one shows a new
      // failure screen. Either way this state may already be gone.
      if (mounted) setState(() => _retrying = false);
    }
  }

  /// Whether [error] means this build cannot read the data on the device.
  ///
  /// Storage newer than the build understands, or a build missing a step of
  /// the migration chain, fails the same way on every attempt. Retrying
  /// cannot help, and reinstalling is the wrong advice: it is not certain to
  /// remove the data (iOS Keychain items survive an uninstall), and the fix
  /// is a build that can read it.
  static bool _needsAppUpdate(Object error) =>
      error is StorageDowngradeException || error is MigrationPathException;

  @override
  Widget build(BuildContext context) {
    final error = widget.error;
    final onRetry = widget.onRetry;
    final needsAppUpdate = _needsAppUpdate(error);
    return MaterialApp(
      title: 'Flutter Starter',
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              key: StartupFailureApp.bodyKey,
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline, size: 48),
                  const SizedBox(height: 16),
                  const Text(
                    "Couldn't start the app",
                    style: TextStyle(fontSize: 20),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    error is StartupConfigurationError
                        ? 'This build of the app is configured incorrectly, '
                              'so it refuses to start. Nothing has been '
                              'deleted. Trying again or reinstalling this '
                              'build will not help: it has to be rebuilt with '
                              'the setting below corrected.'
                        : needsAppUpdate
                        ? 'This version of the app cannot read the data '
                              'stored on this device. Nothing has been '
                              'deleted. Trying again will not help: an update '
                              'to the app is needed.'
                        : 'Local data could not be prepared. Nothing has '
                              'been deleted. Try again, and if this keeps '
                              'happening, reinstalling the app will start '
                              'from empty local data.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  Text('$error', textAlign: TextAlign.center),
                  if (onRetry != null &&
                      error is! StartupConfigurationError &&
                      !needsAppUpdate) ...[
                    const SizedBox(height: 24),
                    FilledButton(
                      key: StartupFailureApp.retryKey,
                      onPressed: _retrying ? null : () => unawaited(_retry()),
                      child: Text(_retrying ? 'Retrying...' : 'Try again'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
