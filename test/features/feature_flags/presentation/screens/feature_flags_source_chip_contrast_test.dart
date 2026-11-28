// The source chip drew its label in the source's swatch on a 20% tint of
// that swatch, which measured 1.76-2.61:1. Every label must reach WCAG AA
// (4.5:1) against the chip's painted background, in both app themes.

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter/core/accessibility/accessibility_helpers.dart';
import 'package:flutter_starter/features/feature_flags/domain/entities/feature_flag.dart';
import 'package:flutter_starter/features/feature_flags/presentation/providers/feature_flags_providers.dart';
import 'package:flutter_starter/features/feature_flags/presentation/screens/feature_flags_debug_screen.dart';
import 'package:flutter_starter/l10n/app_localizations.dart';
import 'package:flutter_starter/shared/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final (name, theme) in [
    ('light', AppTheme.lightTheme),
    ('dark', AppTheme.darkTheme),
  ]) {
    testWidgets('every source chip label reaches 4.5:1 in the $name theme', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            allFeatureFlagsProvider.overrideWith(
              (ref) async => {
                for (final source in FeatureFlagSource.values)
                  'probe_${source.name}': FeatureFlag(
                    key: 'probe_${source.name}',
                    value: true,
                    source: source,
                  ),
              },
            ),
            featureFlagsInitializationProvider.overrideWith((ref) async {}),
          ],
          child: MaterialApp(
            theme: theme,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: const FeatureFlagsDebugScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Other'));
      await tester.pumpAndSettle();

      expect(find.byType(Chip), findsNWidgets(FeatureFlagSource.values.length));
      for (final source in FeatureFlagSource.values) {
        final label = source.name.toUpperCase();
        final chip = tester.widget<Chip>(
          find.ancestor(of: find.text(label), matching: find.byType(Chip)),
        );
        // What is painted: the chip's colour over the scaffold behind it
        // (the list and its tiles paint no background of their own).
        final background = Color.alphaBlend(
          chip.backgroundColor!,
          theme.scaffoldBackgroundColor,
        );
        final foreground = tester
            .renderObject<RenderParagraph>(find.text(label))
            .text
            .style!
            .color!;
        final ratio = AccessibilityHelpers.getContrastRatio(
          foreground,
          background,
        );
        expect(
          ratio,
          greaterThanOrEqualTo(4.5),
          reason: '$label: ${ratio.toStringAsFixed(2)}:1',
        );
      }
    });
  }
}
