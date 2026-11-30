import 'package:flutter_starter/core/constants/ui_keys.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:patrol/patrol.dart';

import 'app_harness.dart';

/// Live bindings keep scheduling frames; actions poll their visible outcomes.
const nativeFinderConfig = PatrolTesterConfig(
  settlePolicy: SettlePolicy.noSettle,
  printLogs: true,
);

/// Boots the real app and registers cleanup even when an assertion fails.
Future<AppHarness> bootApp(PatrolIntegrationTester $) async {
  final harness = AppHarness();
  addTearDown(() => harness.stop($.tester));
  await harness.boot($.tester);
  await waitForApp($);
  return harness;
}

/// Waits for either authenticated home or the login form after bootstrap.
Future<void> waitForApp(PatrolIntegrationTester $) async {
  await $(
    find.byWidgetPredicate(
      (widget) =>
          widget.key == UiKeys.homeContent || widget.key == UiKeys.loginSubmit,
    ),
  ).waitUntilVisible();
}

/// Signs in through the demo card, or the documented backend sample account.
Future<void> signIn(PatrolIntegrationTester $) async {
  await $(UiKeys.loginSubmit).waitUntilVisible();
  if ($(UiKeys.demoSignInFill).exists) {
    await $(UiKeys.demoSignInFill).tap();
  } else {
    await $(TextField).at(0).enterText('test@example.com');
    await $(TextField).at(1).enterText('password123');
  }
  await $(UiKeys.loginSubmit).tap();
  await $(UiKeys.homeContent).waitUntilVisible();
}

/// Leaves a session through the visible sign-out action.
Future<void> signOut(PatrolIntegrationTester $) async {
  await $(UiKeys.homeSignOut).tap();
  // Routing drops the visible user before native logout cleanup finishes.
  // Restarting at that first login frame could read the old credentials.
  await $(
    find.byWidgetPredicate(
      (widget) =>
          widget is ElevatedButton &&
          widget.key == UiKeys.loginSubmit &&
          widget.onPressed != null,
    ),
  ).waitUntilVisible();
}

/// Makes a fresh install and an already authenticated rerun start alike.
Future<void> ensureSignedOut(PatrolIntegrationTester $) async {
  await waitForApp($);
  if ($(UiKeys.homeContent).exists) await signOut($);
}
