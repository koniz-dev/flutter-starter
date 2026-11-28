// Drives the consent blueprint from docs/guides/security/blueprints.md,
// copied verbatim into lib/ by snippet_check.py: what each button records.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter/core/privacy/consent_manager.dart';
import 'package:flutter_starter/core/storage/secure_storage_service.dart';
import 'package:flutter_starter/snippet_check/consent_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Recording extends ConsentManager {
  _Recording() : super(SecureStorageService());

  final calls = <({bool accepted, Map<String, bool> details})>[];

  @override
  Future<void> recordConsent({
    required bool accepted,
    required Map<String, bool> consentDetails,
  }) async {
    calls.add((accepted: accepted, details: Map.of(consentDetails)));
  }
}

void main() {
  late _Recording manager;

  Future<void> pumpAndTickAnalytics(WidgetTester tester) async {
    manager = _Recording();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [consentManagerProvider.overrideWithValue(manager)],
        child: const MaterialApp(home: ConsentScreen()),
      ),
    );
    await tester.tap(find.text('Analytics'));
    await tester.pump();
  }

  const all = ['analytics', 'crash_reporting', 'marketing'];

  testWidgets('Reject All stores every category false, even a ticked one', (
    tester,
  ) async {
    await pumpAndTickAnalytics(tester);
    await tester.tap(find.text('Reject All'));
    await tester.pump();

    expect(manager.calls.single.accepted, isFalse);
    expect(manager.calls.single.details, {for (final c in all) c: false});
  });

  testWidgets('Accept All stores every category true, even an unticked one', (
    tester,
  ) async {
    await pumpAndTickAnalytics(tester);
    await tester.tap(find.text('Accept All'));
    await tester.pump();

    expect(manager.calls.single.accepted, isTrue);
    expect(manager.calls.single.details, {for (final c in all) c: true});
  });

  testWidgets('saving per-category choices is its own action', (
    tester,
  ) async {
    await pumpAndTickAnalytics(tester);
    await tester.tap(find.text('Save choices'));
    await tester.pump();

    expect(manager.calls.single.details, {
      'analytics': true,
      'crash_reporting': false,
      'marketing': false,
    });
  });
}
