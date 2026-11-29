import 'package:flutter_starter/core/accessibility/accessibility_helpers.dart';
import 'package:flutter_starter/shared/accessibility/accessibility_widgets.dart';
import 'package:flutter_starter/shared/design_system/tokens/app_colors.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('contrast ratio calculation', () {
    final ratio = AccessibilityHelpers.getContrastRatio(
      Colors.black,
      Colors.white,
    );
    expect(ratio, greaterThan(15.0));
  });

  testWidgets('button has semantic label', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AccessibleButton(
          label: 'Submit',
          onPressed: () {},
        ),
      ),
    );
  
    final semantics = tester.getSemantics(find.byType(AccessibleButton));
    expect(semantics.label, contains('Submit'));
  });

  testWidgets('button meets minimum touch target', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: AccessibleButton(label: 'Submit', onPressed: () {}),
          ),
        ),
      ),
    );
  
    final size = tester.getSize(find.byType(AccessibleButton));
    expect(size.width, greaterThanOrEqualTo(48.0));
    expect(size.height, greaterThanOrEqualTo(48.0));
  });

  test('text meets contrast requirements', () {
    final meetsAA = AccessibilityHelpers.meetsContrastRatioAA(
      AppColors.textPrimary,
      AppColors.background,
    );
    expect(meetsAA, isTrue);
  });
}
