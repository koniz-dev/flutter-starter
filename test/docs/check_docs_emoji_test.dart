// `check_docs --emoji` missed the default-emoji code points outside the
// big pictograph blocks: a doc line with an hourglass or a watch passed.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The repository's package config: `dart <file>` with it skips `dart run`'s
/// build-hook step, whose native-asset bundling crashed when several tests
/// ran it at once.
final String _packages = File(
  '.dart_tool/package_config.json',
).absolute.path;

void main() {
  final checker = File('tool/check_docs.dart').absolute.path;
  late Directory repo;

  setUp(() {
    repo = Directory.systemTemp.createTempSync('check_docs_emoji_');
    Directory('${repo.path}/docs').createSync();
  });

  tearDown(() => repo.deleteSync(recursive: true));

  ProcessResult emoji(String line) {
    File('${repo.path}/docs/page.md').writeAsStringSync('# Page\n\n$line\n');
    return Process.runSync('dart', [
      '--packages=$_packages',
      checker,
      '--emoji',
    ], workingDirectory: repo.path);
  }

  const flagged = {
    'U+23F3': '⏳', // hourglass flowing sand
    'U+231B': '⌛', // hourglass done
    'U+23F0': '⏰', // alarm clock
    'U+231A': '⌚', // watch
    'U+23E9': '⏩', // fast-forward
    'U+25FD': '◽', // white medium-small square
  };
  for (final MapEntry(key: code, value: char) in flagged.entries) {
    test('a line with $code fails', () {
      final result = emoji('Status: $char done');

      expect(result.exitCode, 1, reason: '${result.stdout}${result.stderr}');
      expect(result.stderr, contains('docs/page.md:3: emoji ($code)'));
    });
  }

  test("the diagrams' up and down arrows still pass", () {
    final result = emoji('──▼── ──▲');

    expect(result.exitCode, 0, reason: '${result.stdout}${result.stderr}');
  });
}
