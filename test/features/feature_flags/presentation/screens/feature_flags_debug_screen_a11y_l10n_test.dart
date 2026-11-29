// Two defects of the debug screen. Its trailing Switch had no accessible
// name - the node read `label="" tap,toggle` and labeledTapTargetGuideline
// failed in both themes. And its error state and SnackBars rendered
// Failure.message, so under `vi` it showed "Lỗi: Failed to read feature
// flag overrides: PlatformException(read_error)".

import 'dart:ui' show Tristate;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter/core/errors/failures.dart';
import 'package:flutter_starter/core/utils/result.dart';
import 'package:flutter_starter/features/feature_flags/domain/entities/feature_flag.dart';
import 'package:flutter_starter/features/feature_flags/domain/feature_flags_manager.dart';
import 'package:flutter_starter/features/feature_flags/domain/repositories/feature_flags_repository.dart';
import 'package:flutter_starter/features/feature_flags/presentation/providers/feature_flags_providers.dart';
import 'package:flutter_starter/features/feature_flags/presentation/screens/feature_flags_debug_screen.dart';
import 'package:flutter_starter/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

class _MockManager extends Mock implements FeatureFlagsManager {}

class _MockRepository extends Mock implements FeatureFlagsRepository {}

/// The English log text a platform read failure carries.
const _englishMessage =
    'Failed to read feature flag overrides: PlatformException(read_error)';

const _failure = ResultFailure<void>(CacheFailure(_englishMessage));

/// `featureFlagsErrorMessage` around `failureStorage`, from app_vi.arb.
const _viStorageError =
    'Lỗi: Không thể đọc hoặc lưu dữ liệu trên thiết bị này.';

/// Flags in two categories plus one in none, so three sections render.
const _flags = <String, FeatureFlag?>{
  'enable_new_feature': FeatureFlag(
    key: 'enable_new_feature',
    value: true,
    source: FeatureFlagSource.compileTime,
  ),
  'enable_dark_mode': FeatureFlag(
    key: 'enable_dark_mode',
    value: false,
    source: FeatureFlagSource.localOverride,
  ),
  'uncategorized_flag': FeatureFlag(
    key: 'uncategorized_flag',
    value: false,
    source: FeatureFlagSource.remoteConfig,
  ),
};

Widget _app(
  List<Object> overrides, {
  Locale locale = const Locale('en'),
  ThemeData? theme,
}) => ProviderScope(
  retry: (_, _) => null,
  overrides: overrides.cast(),
  child: MaterialApp(
    theme: theme,
    locale: locale,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: const FeatureFlagsDebugScreen(),
  ),
);

/// Taps every collapsed section open, first to last.
Future<void> _expandAll(WidgetTester tester) async {
  final count = find.byType(ExpansionTile).evaluate().length;
  for (var i = 0; i < count; i++) {
    await tester.tap(find.byType(ExpansionTile).at(i));
    await tester.pumpAndSettle();
  }
}

/// Every Text on screen whose content still holds the English log text.
List<String> _englishLeaks(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(find.byType(Text)))
    if ((text.data ?? '').contains('Failed') ||
        (text.data ?? '').contains('PlatformException'))
      text.data!,
];

void main() {
  setUpAll(() {
    registerFallbackValue(
      const FeatureFlagKey(value: 'k', defaultValue: false, description: 'd'),
    );
  });

  late _MockManager manager;

  setUp(() {
    manager = _MockManager();
    when(() => manager.refresh()).thenAnswer((_) async {});
    when(
      () => manager.setLocalOverride(any(), value: any(named: 'value')),
    ).thenAnswer((_) async => _failure);
    when(
      () => manager.clearLocalOverride(any()),
    ).thenAnswer((_) async => _failure);
    when(
      () => manager.clearAllLocalOverrides(),
    ).thenAnswer((_) async => _failure);
  });

  List<Object> flagOverrides() => [
    allFeatureFlagsProvider.overrideWith((ref) async => _flags),
    featureFlagsManagerProvider.overrideWithValue(manager),
  ];

  group('accessible names', () {
    for (final (name, theme) in [
      ('light', ThemeData.light()),
      ('dark', ThemeData.dark()),
    ]) {
      testWidgets('labeledTapTargetGuideline passes with every category '
          'expanded ($name theme)', (tester) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(_app(flagOverrides(), theme: theme));
        await tester.pumpAndSettle();
        await _expandAll(tester);

        expect(find.byType(Switch), findsNWidgets(_flags.length));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      });
    }

    testWidgets('each switch node carries its flag key', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_app(flagOverrides()));
      await tester.pumpAndSettle();
      await _expandAll(tester);

      for (final key in _flags.keys) {
        final tile = find.ancestor(
          of: find.text(key),
          matching: find.byType(ListTile),
        );
        final node = tester.getSemantics(
          find.descendant(of: tile, matching: find.byType(Switch)),
        );
        expect(node.label, key);
        expect(
          node.flagsCollection.isToggled,
          isNot(Tristate.none),
          reason: key,
        );
      }
      handle.dispose();
    });
  });

  group('under vi, failures render through localizedMessage', () {
    testWidgets('the error state', (tester) async {
      final repository = _MockRepository();
      when(repository.getAllFlags).thenAnswer(
        (_) async => const ResultFailure(CacheFailure(_englishMessage)),
      );
      await tester.pumpWidget(
        _app([
          featureFlagsRepositoryProvider.overrideWithValue(repository),
        ], locale: const Locale('vi')),
      );
      await tester.pumpAndSettle();

      expect(find.text(_viStorageError), findsOneWidget);
      expect(_englishLeaks(tester), isEmpty);
    });

    testWidgets('the SnackBar of a failed toggle', (tester) async {
      await tester.pumpWidget(
        _app(flagOverrides(), locale: const Locale('vi')),
      );
      await tester.pumpAndSettle();
      await _expandAll(tester);

      await tester.tap(find.byType(Switch).first);
      await tester.pump();

      expect(find.text(_viStorageError), findsOneWidget);
      expect(_englishLeaks(tester), isEmpty);
    });

    testWidgets('the SnackBar of a failed clear of one override', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(flagOverrides(), locale: const Locale('vi')),
      );
      await tester.pumpAndSettle();
      await _expandAll(tester);

      await tester.longPress(find.text('uncategorized_flag'));
      await tester.pump();

      expect(find.text(_viStorageError), findsOneWidget);
      expect(_englishLeaks(tester), isEmpty);
    });

    testWidgets('the SnackBar of a failed clear of all overrides', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(flagOverrides(), locale: const Locale('vi')),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.clear_all));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextButton).last);
      await tester.pump();

      expect(find.text(_viStorageError), findsOneWidget);
      expect(_englishLeaks(tester), isEmpty);
    });
  });
}
