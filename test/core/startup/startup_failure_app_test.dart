import 'dart:async';

import 'package:flutter_starter/core/startup/startup_failure_app.dart';
import 'package:flutter_starter/core/storage/migration/migration_executor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  // A migration failure used to throw before `runApp`,
  // so the user got a black window on every launch with no recovery path.
  group('StartupFailureApp', () {
    testWidgets('renders a screen instead of an empty window', (tester) async {
      await tester.pumpWidget(
        const StartupFailureApp(error: 'migration exploded'),
      );

      expect(find.byKey(StartupFailureApp.bodyKey), findsOneWidget);
      expect(find.byType(MaterialApp), findsOneWidget);
      expect(find.byType(Scaffold), findsOneWidget);
    });

    testWidgets('names the failure and reassures about local data', (
      tester,
    ) async {
      await tester.pumpWidget(
        const StartupFailureApp(error: 'migration exploded'),
      );

      expect(find.text("Couldn't start the app"), findsOneWidget);
      expect(find.textContaining('migration exploded'), findsOneWidget);
      expect(find.textContaining('Nothing has been deleted'), findsOneWidget);
    });

    testWidgets('a configuration refusal points at the build and offers no '
        'retry', (tester) async {
      await tester.pumpWidget(
        StartupFailureApp(
          error: StartupConfigurationError('BASE_URL is not https'),
          onRetry: () async {},
        ),
      );

      expect(find.textContaining('BASE_URL is not https'), findsOneWidget);
      expect(find.textContaining('has to be rebuilt'), findsOneWidget);
      expect(find.textContaining('reinstalling the app'), findsNothing);
      expect(find.byKey(StartupFailureApp.retryKey), findsNothing);
    });

    // Both fail the same way on every attempt with the same build, so Try
    // again and "reinstalling will start from empty local data" were the
    // wrong advice; the fix is an updated build.
    final unreadableStorage = <String, Object>{
      'StorageDowngradeException': StorageDowngradeException(
        'stored version 5 is newer than supported version 3',
        storedVersion: 5,
        supportedVersion: 3,
      ),
      'MigrationPathException': MigrationPathException(
        'no migration registered from version 2',
        currentVersion: 2,
        targetVersion: 3,
        missingFromVersion: 2,
      ),
    };
    for (final MapEntry(key: name, value: error) in unreadableStorage.entries) {
      testWidgets('a $name says an update is needed and offers no retry', (
        tester,
      ) async {
        await tester.pumpWidget(
          StartupFailureApp(error: error, onRetry: () async {}),
        );

        expect(find.textContaining(name), findsOneWidget);
        expect(
          find.textContaining('an update to the app is needed'),
          findsOneWidget,
        );
        expect(find.textContaining('Nothing has been deleted'), findsOneWidget);
        expect(find.textContaining('reinstalling'), findsNothing);
        expect(find.byKey(StartupFailureApp.retryKey), findsNothing);
      });
    }

    testWidgets('a migration step that throws still offers a retry', (
      tester,
    ) async {
      await tester.pumpWidget(
        StartupFailureApp(
          error: MigrationExecutionException('migration 2 -> 3 threw'),
          onRetry: () async {},
        ),
      );

      expect(find.byKey(StartupFailureApp.retryKey), findsOneWidget);
    });

    testWidgets('offers a retry that calls back', (tester) async {
      var retries = 0;

      await tester.pumpWidget(
        StartupFailureApp(
          error: 'migration exploded',
          onRetry: () async => retries++,
        ),
      );

      await tester.tap(find.byKey(StartupFailureApp.retryKey));
      await tester.pump();

      expect(retries, 1);
    });

    testWidgets('a second tap while a retry is in flight does not retry '
        'again, and the button comes back when it settles', (tester) async {
      var retries = 0;
      final pending = Completer<void>();

      await tester.pumpWidget(
        StartupFailureApp(
          error: 'migration exploded',
          onRetry: () {
            retries++;
            return pending.future;
          },
        ),
      );

      await tester.tap(find.byKey(StartupFailureApp.retryKey));
      await tester.pump();
      await tester.tap(find.byKey(StartupFailureApp.retryKey));
      await tester.pump();

      expect(retries, 1);
      expect(
        tester
            .widget<FilledButton>(find.byKey(StartupFailureApp.retryKey))
            .onPressed,
        isNull,
      );

      // bootstrap() never throws: a failed retry shows a new failure screen
      // and completes normally.
      pending.complete();
      await tester.pump();
      expect(
        tester
            .widget<FilledButton>(find.byKey(StartupFailureApp.retryKey))
            .onPressed,
        isNotNull,
      );
    });

    testWidgets('hides retry when no recovery is offered', (tester) async {
      await tester.pumpWidget(
        const StartupFailureApp(error: 'migration exploded'),
      );

      expect(find.byKey(StartupFailureApp.retryKey), findsNothing);
    });
  });
}
