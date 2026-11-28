/// What makes each `flutter_starter_setup` variable valid.
///
/// Checked by `pre_gen.dart` before anything is written: `post_gen.dart`
/// strips and renames in place, and an invalid name (a hyphenated
/// `my-app`) failed only at `flutter pub get`, after rewriting hundreds of
/// files into a tree a second run could not repair.
library;

import 'dart:convert';

/// Words a Dart package name cannot be, because the name becomes an
/// identifier (`package:<name>/...` and the generated localizations).
const _reservedWords = <String>{
  'assert',
  'break',
  'case',
  'catch',
  'class',
  'const',
  'continue',
  'default',
  'do',
  'else',
  'enum',
  'extends',
  'false',
  'final',
  'finally',
  'for',
  'if',
  'in',
  'is',
  'new',
  'null',
  'rethrow',
  'return',
  'super',
  'switch',
  'this',
  'throw',
  'true',
  'try',
  'var',
  'void',
  'while',
  'with',
};

/// Why [name] is not a valid pub package name, or `null` if it is.
///
/// [dependencies] are the packages the project already resolves (see
/// [lockedPackages]): a package cannot depend on one with its own name, so
/// renaming to `crypto` or `clock` failed at `flutter pub get` - after the
/// hook had rewritten the tree.
String? packageNameProblem(String name, {Set<String> dependencies = const {}}) {
  if (!RegExp(r'^[a-z][a-z0-9_]*$').hasMatch(name)) {
    return 'package_name "$name" must be lowercase letters, digits and '
        'underscores, starting with a letter (for example my_app)';
  }
  if (_reservedWords.contains(name)) {
    return 'package_name "$name" is a Dart reserved word';
  }
  if (dependencies.contains(name)) {
    return 'package_name "$name" is the name of a package this project '
        'depends on (see pubspec.lock); pick another';
  }
  return null;
}

/// The package names listed under `packages:` in a `pubspec.lock`'s text.
Set<String> lockedPackages(String lockText) => {
  for (final match in RegExp(
    r'^  ([a-z][a-z0-9_]*):\s*$',
    multiLine: true,
  ).allMatches(lockText))
    match.group(1)!,
};

/// Kotlin's hard keywords and Java's reserved words. The applicationId is
/// also the package `MainActivity.kt` and the Java Patrol test runner
/// declare, so a segment from either list (`in.acme.shop`, `com.acme.new`)
/// does not compile.
const _jvmKeywords = <String>{
  // Kotlin hard keywords.
  'as', 'break', 'class', 'continue', 'do', 'else', 'false', 'for', 'fun',
  'if', 'in', 'interface', 'is', 'null', 'object', 'package', 'return',
  'super', 'this', 'throw', 'true', 'try', 'typealias', 'typeof', 'val',
  'var', 'when', 'while',
  // Java reserved words and literals.
  'abstract', 'assert', 'boolean', 'byte', 'case', 'catch', 'char', 'const',
  'default', 'double', 'enum', 'extends', 'final', 'finally', 'float',
  'goto', 'implements', 'import', 'instanceof', 'int', 'long', 'native',
  'new', 'private', 'protected', 'public', 'short', 'static', 'strictfp',
  'switch', 'synchronized', 'throws', 'transient', 'void', 'volatile',
};

/// Why [id] is not a valid Android applicationId, or `null` if it is: at
/// least two dot-separated segments, each starting with a letter, holding
/// only letters, digits and underscores, and not a Kotlin or Java keyword.
String? applicationIdProblem(String id) {
  const segment = '[A-Za-z][A-Za-z0-9_]*';
  if (!RegExp('^$segment(\\.$segment)+\$').hasMatch(id)) {
    return 'application_id "$id" must be at least two dot-separated '
        'segments of letters, digits and underscores, each starting with a '
        'letter (for example com.example.my_app)';
  }
  final keywords = id.split('.').where(_jvmKeywords.contains).toList();
  if (keywords.isNotEmpty) {
    return 'application_id "$id" has a segment that is a Kotlin or Java '
        'keyword (${keywords.join(', ')}); MainActivity.kt and the Patrol '
        'test runner use it as their package, which would not compile';
  }
  return null;
}

/// Why [id] is not a valid iOS bundle identifier, or `null` if it is:
/// letters, digits, hyphens and periods only, with no empty segment.
String? iosBundleIdProblem(String id) {
  if (!RegExp(r'^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$').hasMatch(id)) {
    return 'ios_bundle_id "$id" must be dot-separated segments of letters, '
        'digits and hyphens (for example com.example.myApp); underscores are '
        'not allowed';
  }
  return null;
}

/// Why [name] cannot be the app's display name, or `null` if it can.
///
/// Everything else is escaped where it lands; these cannot be:
/// - a blank name;
/// - a control character, a line or paragraph separator, or U+FFFE/U+FFFF,
///   which XML 1.0 (the Android manifest, Info.plist) cannot carry;
/// - `{` or `}`, which the name's ARB entry would read as ICU syntax, so
///   `flutter gen-l10n` fails;
/// - a leading `@` or `?`, which `android:label` reads as a resource
///   reference.
String? displayNameProblem(String name) {
  if (name.trim().isEmpty) return 'app_display_name must not be blank';
  if (RegExp('[\x00-\x1f\x7f\x85\u2028\u2029\ufffe\uffff]').hasMatch(name)) {
    return 'app_display_name must not contain a line break, tab or other '
        'control character';
  }
  if (name.contains('{') || name.contains('}')) {
    return 'app_display_name must not contain { or }: the localizations '
        'read them as ICU syntax';
  }
  if (name.startsWith('@') || name.startsWith('?')) {
    return 'app_display_name must not start with @ or ?: Android reads that '
        'as a resource reference';
  }
  return null;
}

/// [text] escaped for an XML attribute value or element content.
String xmlEscaped(String text) => text
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&apos;');

/// [text] as a double-quoted YAML scalar, quotes included. JSON's string
/// syntax is a subset of YAML's double-quoted style.
String yamlQuoted(String text) => jsonEncode(text);

/// [text] escaped for the inside of a Ruby double-quoted string: `"`, `\`
/// and the `#` that would start an interpolation.
String rubyDoubleQuotedEscaped(String text) =>
    text.replaceAll(r'\', r'\\').replaceAll('"', r'\"').replaceAll('#', r'\#');
