import 'package:flutter_starter/core/constants/ui_keys.dart';
import 'package:flutter_starter/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:patrol/patrol.dart';

import 'helpers/auth_actions.dart';

Finder _row(String title) => find.ancestor(
  of: find.text(title),
  matching: find.byType(ListTile),
);

Future<void> _openTasks(PatrolIntegrationTester $) async {
  await $(UiKeys.homeDestination('tasks')).tap();
  await $(FloatingActionButton).waitUntilVisible();
}

/// Registers the removable sample's native persistence scenario.
void registerTasksScenario() {
  patrolTest(
    'E2E: task CRUD persists across repeated app boots',
    ($) async {
      final harness = await bootApp($);
      // Repeat on the same installation, starting with the previous session.
      for (var iteration = 1; iteration <= 2; iteration++) {
        $.log('Task persistence iteration $iteration');
        await ensureSignedOut($);
        await signIn($);
        await _openTasks($);
        final l10n = AppLocalizations.of(
          $.tester.element(find.byType(Scaffold).last),
        )!;
        final title = 'Patrol persistence $iteration';
        final edited = '$title updated';
        final description = 'Updated description $iteration';
        await $(find.text(l10n.noTasks)).waitUntilVisible();

        await $(FloatingActionButton).tap();
        await $(AlertDialog).waitUntilVisible();
        final dialogFields = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextFormField),
        );
        await $(dialogFields.at(0)).enterText(title);
        await $(dialogFields.at(1)).enterText('Initial description');
        await $(find.widgetWithText(ElevatedButton, l10n.add)).tap();
        await $(find.text(title)).waitUntilVisible();

        await $(_row(title)).tap();
        await $(find.byIcon(Icons.save)).waitUntilVisible();
        await $(find.byType(TextFormField).at(0)).enterText(edited);
        await $(find.byType(TextFormField).at(1)).enterText(description);
        await $(find.byIcon(Icons.save)).tap();
        await $(find.text(edited)).waitUntilVisible();

        final checkbox = find.descendant(
          of: _row(edited),
          matching: find.byType(Checkbox),
        );
        await $(checkbox).tap();
        await $(
          find.descendant(
            of: _row(edited),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Checkbox &&
                  widget.value == true &&
                  widget.onChanged != null,
            ),
          ),
        ).waitUntilVisible();

        await harness.restart($.tester);
        await waitForApp($);
        expect($(UiKeys.homeContent), findsOneWidget);
        await _openTasks($);
        await $(find.text(edited)).waitUntilVisible();
        expect($.tester.widget<Checkbox>(checkbox).value, isTrue);
        expect(
          find.descendant(of: _row(edited), matching: find.text(description)),
          findsOneWidget,
        );

        await $(
          find.descendant(
            of: _row(edited),
            matching: find.byType(PopupMenuButton<String>),
          ),
        ).tap();
        await $(find.byIcon(Icons.delete)).tap();
        await $(AlertDialog).waitUntilVisible();
        await $(find.widgetWithText(ElevatedButton, l10n.delete)).tap();
        await $(find.text(l10n.noTasks)).waitUntilVisible();
        expect(find.text(edited), findsNothing);

        await harness.restart($.tester);
        await waitForApp($);
        await _openTasks($);
        await $(find.text(l10n.noTasks)).waitUntilVisible();
        expect(find.text(edited), findsNothing);
        await $(BackButton).tap();
        await $(UiKeys.homeContent).waitUntilVisible();
      }
    },
    config: nativeFinderConfig,
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
