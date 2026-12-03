// The language switcher applied a choice the store had rejected and said
// nothing, so the language silently reverted on the next launch.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter/core/localization/localization_providers.dart';
import 'package:flutter_starter/core/localization/localization_service.dart';
import 'package:flutter_starter/l10n/app_localizations.dart';
import 'package:flutter_starter/shared/widgets/language_switcher.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

class _Service extends Mock implements LocalizationService {}

// The message is in the language just chosen, not the one being left.
final AppLocalizations _vi = lookupAppLocalizations(const Locale('vi'));

Future<ProviderContainer> _pump(
  WidgetTester tester, {
  required bool saved,
  required Widget home,
}) async {
  final service = _Service();
  when(() => service.setCurrentLocale(any())).thenAnswer((_) async => saved);
  final container = ProviderContainer(
    overrides: [
      localizationServiceProvider.overrideWithValue(service),
      currentLocaleProvider.overrideWith((ref) async => const Locale('en')),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      // Follows the chosen locale, as the app's MaterialApp does.
      child: Consumer(
        builder: (context, ref, _) => MaterialApp(
          locale: ref.watch(localeStateProvider),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: home,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

void main() {
  setUpAll(() => registerFallbackValue(const Locale('en')));

  for (final saved in [false, true]) {
    testWidgets('LanguageSwitcher: a ${saved ? 'stored' : 'rejected'} write '
        '${saved ? 'shows nothing' : 'says the choice was not saved'}', (
      tester,
    ) async {
      final container = await _pump(
        tester,
        saved: saved,
        home: const Scaffold(body: LanguageSwitcher()),
      );
      await tester.tap(find.byType(LanguageSwitcher));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tiếng Việt'));
      await tester.pumpAndSettle();

      expect(container.read(localeStateProvider).languageCode, 'vi');
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text(_vi.failureStorage), saved ? findsNothing : findsOne);
    });
  }

  testWidgets('LanguageSelectionScreen: a rejected write says the choice was '
      'not saved after the screen closes', (tester) async {
    await _pump(
      tester,
      saved: false,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const LanguageSelectionScreen(),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tiếng Việt'));
    await tester.pumpAndSettle();

    expect(find.byType(LanguageSelectionScreen), findsNothing);
    expect(find.text(_vi.failureStorage), findsOne);
  });
}
