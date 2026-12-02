import 'package:flutter_starter/core/constants/app_constants.dart';
import 'package:flutter_starter/core/contracts/storage_contracts.dart';
import 'package:material_ui/material_ui.dart';

/// Supported locales in the application
///
/// This enum is the **single source of truth** for which locales the app
/// offers: [LocalizationService.supportedLocales] is derived from it rather
/// than maintained separately. It must stay in step with the generated
/// `AppLocalizations.supportedLocales` (which follows the ARB files in
/// `lib/l10n/`); `test/core/localization/supported_locales_test.dart` fails if
/// the two ever drift.
///
/// [displayName] and [regionDisplayName] are endonyms - deliberately written
/// in the language they name, as a language picker should be, so they are not
/// translated through the ARBs.
enum SupportedLocale {
  /// English (United States)
  en(Locale('en', 'US'), 'English', 'English (United States)'),

  /// Spanish (Spain)
  es(Locale('es', 'ES'), 'Español', 'Español (España)'),

  /// Arabic (Saudi Arabia)
  ar(Locale('ar', 'SA'), 'العربية', 'العربية (السعودية)'),

  /// Vietnamese (Vietnam)
  vi(Locale('vi', 'VN'), 'Tiếng Việt', 'Tiếng Việt (Việt Nam)');

  /// Creates a [SupportedLocale] with the given [locale], [displayName] and
  /// [regionDisplayName]
  SupportedLocale(this.locale, this.displayName, this.regionDisplayName);

  /// The locale object
  final Locale locale;

  /// Display name of the locale, in that locale's own language
  final String displayName;

  /// Display name including the region, in that locale's own language
  final String regionDisplayName;

  /// Get locale from language code
  static SupportedLocale? fromLanguageCode(String? languageCode) {
    if (languageCode == null) return null;
    for (final supportedLocale in SupportedLocale.values) {
      if (supportedLocale.locale.languageCode == languageCode) {
        return supportedLocale;
      }
    }
    return null;
  }

  /// Get locale from locale string
  ///
  /// Accepts both the Dart/ICU underscore form (`en_US`) and the BCP-47 hyphen
  /// form (`en-US`) that a browser's `navigator.language` reports.
  static SupportedLocale? fromLocaleString(String? localeString) {
    if (localeString == null) return null;
    final parts = localeString.split(RegExp('[_-]'));
    if (parts.isEmpty) return null;
    return fromLanguageCode(parts[0]);
  }

  /// The locale used when nothing else resolves
  static SupportedLocale get fallback => SupportedLocale.en;
}

/// Service for managing application localization
class LocalizationService {
  /// Creates a [LocalizationService] with the given [storageService]
  LocalizationService({required IKeyValueStore storageService})
    : _storageService = storageService;

  final IKeyValueStore _storageService;

  /// Storage key for language preference
  static const String _languageKey = AppConstants.languageKey;

  /// Default locale
  static Locale get defaultLocale => SupportedLocale.fallback.locale;

  /// The supported locale that best matches the device's language list.
  ///
  /// Walks [preferred], or the platform's preferred locales, in order and
  /// returns the first whose language this app ships; [defaultLocale] when
  /// none matches. Used whenever the user has stored no choice, so a device
  /// set to Vietnamese opens in Vietnamese rather than always in
  /// [defaultLocale]. The device's region is kept (see [withDeviceRegion]),
  /// so an en_GB device formats dates the British way.
  static Locale deviceLocale([List<Locale>? preferred]) {
    final locales = preferred ?? _platformLocales;
    for (final locale in locales) {
      final supported = SupportedLocale.fromLanguageCode(locale.languageCode);
      if (supported != null) return withDeviceRegion(supported, locales);
    }
    return defaultLocale;
  }

  /// [supported]'s language with the region the device pairs it with.
  ///
  /// The first locale in [preferred], or the platform's preferred locales,
  /// that has [supported]'s language and a country supplies the country, so
  /// an en_GB device choosing English gets en_GB and an es_MX device gets
  /// es_MX - their dates, numbers and default currency follow. With no such
  /// locale, [SupportedLocale.locale] and its default region.
  static Locale withDeviceRegion(
    SupportedLocale supported, [
    List<Locale>? preferred,
  ]) {
    final languageCode = supported.locale.languageCode;
    for (final locale in preferred ?? _platformLocales) {
      final countryCode = locale.countryCode;
      if (locale.languageCode == languageCode &&
          countryCode != null &&
          countryCode.isNotEmpty) {
        return Locale(languageCode, countryCode);
      }
    }
    return supported.locale;
  }

  /// A `localeListResolutionCallback` for `MaterialApp` that keeps the region.
  ///
  /// The default resolution maps a requested locale to an entry of
  /// [supportedLocales] by language, so a requested en_GB would be reported
  /// by `Localizations.localeOf` as en_US. This returns the first requested
  /// locale as is when its language is one the app ships, and `null`
  /// otherwise, which leaves the default resolution in charge.
  static Locale? resolveLocale(
    List<Locale>? locales,
    Iterable<Locale> supportedLocales,
  ) {
    final first = locales == null || locales.isEmpty ? null : locales.first;
    if (first == null) return null;
    return SupportedLocale.fromLanguageCode(first.languageCode) == null
        ? null
        : first;
  }

  /// The platform's preferred locales, read through the binding so that a
  /// test's `platformDispatcher.localesTestValue` applies.
  ///
  /// `ensureInitialized` returns the existing binding when there is one.
  static List<Locale> get _platformLocales =>
      WidgetsFlutterBinding.ensureInitialized().platformDispatcher.locales;

  /// List of supported locales
  ///
  /// Derived from [SupportedLocale] so there is one list to maintain, not two.
  static List<Locale> get supportedLocales => [
    for (final supportedLocale in SupportedLocale.values)
      supportedLocale.locale,
  ];

  /// The stored language choice, or the [deviceLocale] when there is none
  ///
  /// A stored choice always wins over the device. A stored value the app
  /// does not support, or a storage error, also falls back to the device.
  Future<Locale> getCurrentLocale() async {
    try {
      final languageCode = await _storageService.getString(_languageKey);
      final supportedLocale = SupportedLocale.fromLanguageCode(languageCode);
      // Only the language is stored; the region comes from the device.
      return supportedLocale == null
          ? deviceLocale()
          : withDeviceRegion(supportedLocale);
    } on Exception {
      return deviceLocale();
    }
  }

  /// Set current locale and save to storage
  Future<bool> setCurrentLocale(Locale locale) async {
    try {
      final success = await _storageService.setString(
        _languageKey,
        locale.languageCode,
      );
      return success;
    } on Exception {
      return false;
    }
  }

  /// Check if locale is RTL (Right-to-Left)
  static bool isRTL(Locale locale) {
    return locale.languageCode == 'ar' ||
        locale.languageCode == 'he' ||
        locale.languageCode == 'fa' ||
        locale.languageCode == 'ur';
  }

  /// Get text direction for locale
  static TextDirection getTextDirection(Locale locale) {
    return isRTL(locale) ? TextDirection.rtl : TextDirection.ltr;
  }
}
