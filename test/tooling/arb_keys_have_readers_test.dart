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
  test('every key in app_en.arb has a reader in the project', () {
    final arb = jsonDecode(
      File('lib/l10n/app_en.arb').readAsStringSync(),
    ) as Map<String, dynamic>;
    final keys = arb.keys.where((k) => !k.startsWith('@'));

    // The same places tool/strip_sample_features.dart looks when it decides
    // which keys a strip keeps, so a stripped tree never fails this test
    // over a key the strip kept on purpose. A heuristic: any `.<key>` member
    // access counts, so a generic key such as `save` cannot be proven unread.
    final source = StringBuffer();
    for (final root in [
      'lib',
      'test',
      'integration_test',
      'examples',
      'tool',
    ]) {
      final dir = Directory(root);
      if (!dir.existsSync()) continue;
      for (final entity in dir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        if (entity.path.startsWith('lib${Platform.pathSeparator}l10n')) {
          continue;
        }
        source.writeln(entity.readAsStringSync());
      }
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
          'ARB keys with no reader: remove them from every ARB file '
          'and run flutter gen-l10n, or list a documented example here.',
    );
  });
}
