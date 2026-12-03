import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flutter_starter/core/localization/localization_extensions.dart';
import 'package:flutter_starter/core/localization/localization_providers.dart';
import 'package:flutter_starter/core/localization/localization_service.dart';
import 'package:flutter_starter/shared/accessibility/accessibility_widgets.dart';
import 'package:flutter_starter/shared/design_system/tokens/app_colors.dart';
import 'package:material_ui/material_ui.dart';

/// The entry that stands for [locale] in a language list: the current locale
/// can carry the device's region (en_GB), and the entries carry their
/// language's default one (en_US), so they compare by language.
Locale _entryFor(Locale locale) =>
    SupportedLocale.fromLanguageCode(locale.languageCode)?.locale ?? locale;

/// The locale to apply for a picked [entry]: its language with the region
/// the device pairs it with, the same locale the stored choice restores.
Locale _withDeviceRegion(Locale entry) {
  final supported = SupportedLocale.fromLanguageCode(entry.languageCode);
  return supported == null
      ? entry
      : LocalizationService.withDeviceRegion(supported);
}

/// Language switcher widget
///
/// Displays a button that opens a dialog to select the app language.
/// The app updates immediately and the selected language is persisted; if
/// the store rejects the write, a SnackBar says it was not saved.
class LanguageSwitcher extends ConsumerWidget {
  /// Creates a [LanguageSwitcher] widget
  const LanguageSwitcher({super.key, this.icon = Icons.language, this.tooltip});

  /// Icon to display
  final IconData icon;

  /// Tooltip text
  final String? tooltip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final currentLocale = ref.watch<Locale>(localeStateProvider);

    return AccessibleIconButton(
      icon: icon,
      onPressed: () => _showLanguageDialog(context, ref, currentLocale),
      semanticLabel: tooltip ?? l10n.selectLanguage,
      tooltip: tooltip ?? l10n.selectLanguage,
      semanticHint: l10n.selectLanguageHint,
    );
  }

  Future<void> _showLanguageDialog(
    BuildContext context,
    WidgetRef ref,
    Locale currentLocale,
  ) async {
    final ownerContext = context;
    final l10n = context.l10n;
    final localizationService = ref.read<LocalizationService>(
      localizationServiceProvider,
    );

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.selectLanguage),
        content: RadioGroup<Locale>(
          groupValue: _entryFor(currentLocale),
          onChanged: (locale) async {
            if (locale != null && ownerContext.mounted) {
              final notifier = ref.read(localeStateProvider.notifier);
              final saved = await localizationService.setCurrentLocale(locale);
              // The dialog may outlive the widget that supplied its ref.
              if (!ownerContext.mounted) return;
              notifier.locale = _withDeviceRegion(locale);
              if (!saved) _reportNotSaved(ownerContext);
              if (context.mounted) {
                Navigator.of(context).pop();
              }
            }
          },
          // Scrolls so the list fits a phone in landscape, where the four
          // tiles, the title and the actions are taller than the screen.
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: SupportedLocale.values.map((supportedLocale) {
                return RadioListTile<Locale>(
                  title: Text(supportedLocale.displayName),
                  value: supportedLocale.locale,
                );
              }).toList(),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
        ],
      ),
    );
  }
}

/// Language switcher as a dropdown menu item
///
/// Can be used in AppBar actions or other menus
class LanguageSwitcherMenuItem extends ConsumerWidget {
  /// Creates a [LanguageSwitcherMenuItem] widget
  const LanguageSwitcherMenuItem({super.key, this.icon = Icons.language});

  /// Icon to display
  final IconData icon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final currentLocale = ref.watch<Locale>(localeStateProvider);

    return ListTile(
      leading: Icon(icon),
      title: Text(l10n.language),
      // `firstWhere` without `orElse` used to throw `Bad state: No element`
      // here and red-screen the containing route, because `LocaleNotifier`
      // accepts any `Locale` (its value comes from unvalidated storage).
      subtitle: Text(
        (SupportedLocale.fromLanguageCode(currentLocale.languageCode) ??
                SupportedLocale.fallback)
            .displayName,
      ),
      onTap: () => _showLanguageDialog(context, ref, currentLocale),
    );
  }

  Future<void> _showLanguageDialog(
    BuildContext context,
    WidgetRef ref,
    Locale currentLocale,
  ) async {
    final ownerContext = context;
    final l10n = context.l10n;
    final localizationService = ref.read<LocalizationService>(
      localizationServiceProvider,
    );

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.selectLanguage),
        content: RadioGroup<Locale>(
          groupValue: _entryFor(currentLocale),
          onChanged: (locale) async {
            if (locale != null && ownerContext.mounted) {
              final notifier = ref.read(localeStateProvider.notifier);
              final saved = await localizationService.setCurrentLocale(locale);
              // The dialog may outlive the widget that supplied its ref.
              if (!ownerContext.mounted) return;
              notifier.locale = _withDeviceRegion(locale);
              if (!saved) _reportNotSaved(ownerContext);
              if (context.mounted) {
                Navigator.of(context).pop();
              }
            }
          },
          // Scrolls so the list fits a phone in landscape, where the four
          // tiles, the title and the actions are taller than the screen.
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: SupportedLocale.values.map((supportedLocale) {
                return RadioListTile<Locale>(
                  title: Text(supportedLocale.displayName),
                  value: supportedLocale.locale,
                );
              }).toList(),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
        ],
      ),
    );
  }
}

/// Language selection screen
///
/// A full screen for language selection
class LanguageSelectionScreen extends ConsumerWidget {
  /// Creates a [LanguageSelectionScreen] widget
  const LanguageSelectionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final currentLocale = ref.watch<Locale>(localeStateProvider);
    final localizationService = ref.read<LocalizationService>(
      localizationServiceProvider,
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.selectLanguage)),
      body: RadioGroup<Locale>(
        groupValue: _entryFor(currentLocale),
        onChanged: (locale) async {
          if (locale != null) {
            final notifier = ref.read(localeStateProvider.notifier);
            final saved = await localizationService.setCurrentLocale(locale);
            if (context.mounted) {
              notifier.locale = _withDeviceRegion(locale);
              // The messenger outlives this screen, which closes next.
              if (!saved) _reportNotSaved(context);
              Navigator.of(context).pop();
            }
          }
        },
        child: ListView(
          children: SupportedLocale.values.map((supportedLocale) {
            final isSelected =
                currentLocale.languageCode ==
                supportedLocale.locale.languageCode;
            return RadioListTile<Locale>(
              title: Text(supportedLocale.displayName),
              subtitle: Text(supportedLocale.regionDisplayName),
              value: supportedLocale.locale,
              secondary: isSelected
                  ? const Icon(Icons.check_circle, color: AppColors.success)
                  : null,
            );
          }).toList(),
        ),
      ),
    );
  }
}

/// Tells the user the language they picked was applied but not stored, so
/// it will not survive a restart.
///
/// [LocalizationService.setCurrentLocale] returns false when the store
/// rejects the write; the choice still applies for this session. The text is
/// looked up when the SnackBar builds, below the app's [Localizations], so it
/// is in the language just chosen rather than the one being left.
void _reportNotSaved(BuildContext context) {
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
    SnackBar(
      content: Builder(
        builder: (context) => Text(context.l10n.failureStorage),
      ),
    ),
  );
}
