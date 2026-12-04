// Twenty ARB keys - an HTTP-status message set, the language names, a few
// leftovers - were read by nothing in lib/, yet translators maintained them in
// four languages, and the unused status set contradicted the failure messages
// the app does show. Every key in the template ARB must have a reader.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Keys kept on purpose without a reader in lib/.
const Set<String> _documentedExamples = {
  // docs/guides/features/internationalization-guide.md uses it as the
  // plural example.
  'itemCount',
};

void main() {
  test('every key in app_en.arb is read somewhere in lib/', () {
    final arb = jsonDecode(
      File('lib/l10n/app_en.arb').readAsStringSync(),
    ) as Map<String, dynamic>;
    final keys = arb.keys.where((k) => !k.startsWith('@'));

    final source = StringBuffer();
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      if (entity.path.contains('${Platform.pathSeparator}l10n')) continue;
      source.writeln(entity.readAsStringSync());
    }
    final text = source.toString();

    final unread = [
      for (final key in keys)
        if (!_documentedExamples.contains(key) &&
            !RegExp('\\.$key\\b').hasMatch(text))
          key,
    ];
    expect(
      unread,
      isEmpty,
      reason:
          'ARB keys with no reader in lib/: remove them from every ARB file '
          'and run flutter gen-l10n, or list a documented example here.',
    );
  });
}
