import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter/core/localization/localization_providers.dart';
import 'package:flutter_starter/core/localization/localization_service.dart';
import 'package:flutter_starter/features/home/presentation/screens/home_screen.dart';
import 'package:flutter_starter/l10n/app_localizations.dart';
import 'package:flutter_starter/l10n/app_localizations_en.dart';
import 'package:flutter_starter/main.dart';
import 'package:flutter_starter/shared/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A locale notifier pinned to a non-English, non-default locale.
class _FixedLocale extends LocaleNotifier {
  static const pinned = Locale('vi');

  @override
  Locale build() => pinned;
}

class _TitleLocale extends LocaleNotifier {
  _TitleLocale(this.value);

  final Locale value;

  @override
  Locale build() => value;
}

class _ProbeTitle extends AppLocalizationsEn {
  @override
  String get appTitle => 'Localized title probe';
}

class _ProbeTitleDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _ProbeTitleDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<AppLocalizations> load(Locale locale) async => _ProbeTitle();

  @override
  bool shouldReload(_ProbeTitleDelegate old) => false;
}

void main() {
  // Regression guard. On a real device `pumpAndSettle` never returns,
  // and the natural suspicion is that the app tree schedules frames forever.
  // It does not: under the standard test binding the whole app - router,
  // Riverpod scope, localization and the initial route - reaches an idle frame.
  //
  // That makes this test the control. If it ever starts timing out, something
  // in `lib/` really has begun scheduling frames continuously, and that is a
  // battery and jank bug on device, not just a test problem. The device-side
  // timeout is a property of Patrol's live binding instead; see
  // `test/helpers/pump_app.dart` and `integration_test/README.md`.
  group('full app reaches an idle frame', () {
    testWidgets('pumpAndSettle on the whole app does not time out', (
      tester,
    ) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(container: container, child: const MyApp()),
      );

      // A generous but finite timeout: this throws `pumpAndSettle timed out`
      // rather than hanging if the tree ever stops quiescing.
      final frames = await tester.pumpAndSettle(const Duration(seconds: 10));

      // Settling in a finite number of frames IS the assertion - a tree that
      // schedules frames forever never gets here.
      expect(frames, greaterThan(0));
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  });

  group('MyApp', () {
    for (final locale in LocalizationService.supportedLocales) {
      testWidgets('localized app title uses the display name in $locale', (
        tester,
      ) async {
        final container = ProviderContainer(
          overrides: [
            localeStateProvider.overrideWith(() => _TitleLocale(locale)),
          ],
        );
        addTearDown(container.dispose);
        await tester.pumpWidget(
          UncontrolledProviderScope(container: container, child: const MyApp()),
        );
        await tester.pumpAndSettle(const Duration(seconds: 5));

        final materialApp = tester.widget<MaterialApp>(
          find.byType(MaterialApp),
        );
        expect(materialApp.locale, locale);
        expect(materialApp.onGenerateTitle, isNotNull);
        // Both rename paths rewrite this expected display name, and a strip
        // must preserve it in every locale and in the Title widget.
        expect(
          tester.widget<Title>(find.byType(Title)).title,
          'Flutter Starter',
        );
      });
    }

    testWidgets('localized app title reads the active localization', (
      tester,
    ) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(container: container, child: const MyApp()),
      );
      await tester.pumpAndSettle();
      final callback = tester
          .widget<MaterialApp>(find.byType(MaterialApp))
          .onGenerateTitle;
      expect(callback, isNotNull);

      String? resolved;
      await tester.pumpWidget(
        Localizations(
          locale: const Locale('en'),
          delegates: const [
            _ProbeTitleDelegate(),
            GlobalWidgetsLocalizations.delegate,
          ],
          child: Builder(
            builder: (context) {
              resolved = callback!(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(resolved, 'Localized title probe');
    });

    // These used to check only that a theme
    // existed, so swapping the light and dark themes still passed.
    testWidgets('criterion 1: theme is AppTheme.lightTheme', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(container: container, child: const MyApp()),
      );

      final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(materialApp.theme, AppTheme.lightTheme);
      expect(materialApp.theme!.brightness, Brightness.light);
    });

    testWidgets('criterion 1: darkTheme is AppTheme.darkTheme', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(container: container, child: const MyApp()),
      );

      final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(materialApp.darkTheme, AppTheme.darkTheme);
      expect(materialApp.darkTheme!.brightness, Brightness.dark);
    });

    testWidgets('should configure router correctly', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(container: container, child: const MyApp()),
      );

      await tester.pumpAndSettle(const Duration(seconds: 5));

      final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(materialApp.routerConfig, isNotNull);
    });

    testWidgets('should configure localization delegates', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(container: container, child: const MyApp()),
      );

      final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(materialApp.localizationsDelegates, isNotNull);
      expect(materialApp.localizationsDelegates!.length, 4);
    });

    testWidgets('should configure supported locales', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(container: container, child: const MyApp()),
      );

      final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(materialApp.supportedLocales, isNotNull);
      expect(materialApp.supportedLocales.length, greaterThan(0));
    });

    // This used to check only that a locale existed, so hard-coding
    // `locale: const Locale('en')` in main.dart still passed.
    testWidgets('criterion 2: MaterialApp.locale follows localeStateProvider', (
      tester,
    ) async {
      final container = ProviderContainer(
        overrides: [localeStateProvider.overrideWith(_FixedLocale.new)],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(container: container, child: const MyApp()),
      );

      await tester.pump();

      final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(materialApp.locale, _FixedLocale.pinned);
    });

    testWidgets('should configure text direction from provider', (
      tester,
    ) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(container: container, child: const MyApp()),
      );

      await tester.pump();

      // The builder should wrap content in Directionality
      final directionality = find.byType(Directionality);
      expect(directionality, findsWidgets);
    });

    testWidgets('should wrap content in RepaintBoundary', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(container: container, child: const MyApp()),
      );

      await tester.pump();

      // The builder should wrap content in RepaintBoundary
      final repaintBoundary = find.byType(RepaintBoundary);
      expect(repaintBoundary, findsWidgets);
    });
  });

  group('HomeScreen', () {
    testWidgets('should create HomeScreen widget', (tester) async {
      const homeScreen = HomeScreen();
      expect(homeScreen, isA<ConsumerWidget>());
    });

    testWidgets('should display welcome message', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: LocalizationService.supportedLocales,
            home: const HomeScreen(),
          ),
        ),
      );

      expect(
        find.text('Welcome to Flutter Starter with Clean Architecture!'),
        findsOneWidget,
      );
    });

    testWidgets('should have app bar with title', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: LocalizationService.supportedLocales,
            home: const HomeScreen(),
          ),
        ),
      );

      expect(find.text('Flutter Starter'), findsWidgets);
    });
  });
}
