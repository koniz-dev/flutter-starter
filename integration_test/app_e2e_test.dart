import 'package:flutter_starter/core/constants/ui_keys.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:patrol/patrol.dart';

import 'helpers/auth_actions.dart';
import 'tasks_scenario.dart';

void main() {
  patrolTest('E2E: app boots to a usable login screen', ($) async {
    await bootApp($);
    await ensureSignedOut($);
    expect($(UiKeys.loginSubmit), findsOneWidget);
    await $(TextField).at(0).enterText('test@example.com');
    await $(TextField).at(1).enterText('password123');
    expect($('test@example.com'), findsOneWidget);
  }, config: nativeFinderConfig);

  patrolTest('E2E: restored session and persisted logout', ($) async {
    final harness = await bootApp($);
    await ensureSignedOut($);
    await signIn($);

    await harness.restart($.tester);
    await waitForApp($);
    expect($(UiKeys.homeContent), findsOneWidget);

    await signOut($);
    await harness.restart($.tester);
    await waitForApp($);
    expect($(UiKeys.loginSubmit), findsOneWidget);

    await signIn($);
    expect($(UiKeys.homeContent), findsOneWidget);
  }, config: nativeFinderConfig);

  registerTasksScenario();
}
