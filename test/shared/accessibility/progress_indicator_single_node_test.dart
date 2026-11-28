import 'package:flutter/rendering.dart';
import 'package:flutter_starter/l10n/app_localizations.dart';
import 'package:flutter_starter/shared/accessibility/accessibility_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// AccessibleProgressIndicator's Semantics let LinearProgressIndicator add a
// second node beside it: no label, and a value of "50" in every locale. A
// screen reader announced the progress twice.

/// Every semantics node carrying a label or a value, in tree order.
List<SemanticsData> _announced(WidgetTester tester) {
  final nodes = <SemanticsData>[];
  bool visit(SemanticsNode node) {
    final data = node.getSemanticsData();
    if (data.label.isNotEmpty || data.value.isNotEmpty) nodes.add(data);
    node.visitChildren(visit);
    return true;
  }

  visit(
    tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  return nodes;
}

void main() {
  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('value 0.5 is one node with the label and the $locale '
        'percentage', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(
            body: AccessibleProgressIndicator(
              value: 0.5,
              semanticLabel: 'Upload',
            ),
          ),
        ),
      );

      final l10n = await AppLocalizations.delegate.load(locale);
      final nodes = _announced(tester);
      expect(nodes, hasLength(1), reason: '$nodes');
      expect(nodes.single.label, 'Upload');
      expect(nodes.single.value, l10n.percentValue(50));
      handle.dispose();
    });
  }
}
