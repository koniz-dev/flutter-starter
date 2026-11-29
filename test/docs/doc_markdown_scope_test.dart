// The link, `--dart-define` and `flutter test` path checks each kept their
// own list of roots, and each list missed markdown: a broken link in
// `ios/**/README.md` or `.github/*.md`, a missing `flutter test` path in
// test/README.md and `--dart-define=NOT_A_KEY` in CONTRIBUTING.md or
// CLAUDE.md all passed. They now read every `*.md` Git tracks or would
// add - untracked but not ignored - minus `docCheckExclusions`.

@TestOn('!windows')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/doc_fences.dart';

/// The repository's package config: `dart <file>` with it skips `dart run`'s
/// build-hook step, whose native-asset bundling crashed when several tests
/// ran it at once.
final String _packages = File(
  '.dart_tool/package_config.json',
).absolute.path;

void main() {
  test(
    'the checks read every non-ignored markdown file but the exclusions',
    () {
      final tracked =
          (Process.runSync('git', [
                    'ls-files',
                    '-z',
                    '--cached',
                    '--others',
                    '--exclude-standard',
                    '--',
                    '*.md',
                  ]).stdout
                  as String)
              .split('\x00')
              .where((p) => p.isNotEmpty && File(p).existsSync())
              .where(
                (p) => !docCheckExclusions.any(
                  (e) => e.endsWith('/') ? p.startsWith(e) : p == e,
                ),
              )
              .toSet();
      final read = {
        for (final f in docMarkdownFiles(Directory.current))
          f.path.substring(Directory.current.path.length + 1),
      };

      expect(tracked, isNotEmpty);
      expect(read, tracked);
    },
  );

  group('in a Git checkout', () {
    final checker = File('tool/check_docs.dart').absolute.path;
    late Directory repo;

    ProcessResult git(List<String> args) =>
        Process.runSync('git', args, workingDirectory: repo.path);

    void write(String path, String body) {
      File('${repo.path}/$path')
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(body);
    }

    ProcessResult check(String flag) => Process.runSync('dart', [
      '--packages=$_packages',
      checker,
      flag,
    ], workingDirectory: repo.path);

    setUp(() {
      repo = Directory.systemTemp.createTempSync('doc_scope_');
      git(['init', '-q']);
      write('docs/index.md', '# Index\n');
      write(
        'lib/core/config/dart_defines.dart',
        File('lib/core/config/dart_defines.dart').readAsStringSync(),
      );
    });

    tearDown(() => repo.deleteSync(recursive: true));

    void track() => git(['add', '-A']);

    test('a broken link in ios/**/README.md or .github/*.md fails', () {
      write(
        'ios/Runner/Assets.xcassets/LaunchImage.imageset/README.md',
        '[x](gone.md)\n',
      );
      write('.github/PULL_REQUEST_TEMPLATE.md', '[x](gone.md)\n');
      track();

      final result = check('--links');

      expect(result.exitCode, 1, reason: '${result.stdout}${result.stderr}');
      expect(
        result.stderr,
        contains('LaunchImage.imageset/README.md:1: missing path -> gone.md'),
      );
      expect(
        result.stderr,
        contains('.github/PULL_REQUEST_TEMPLATE.md:1: missing path'),
      );
    });

    test('a missing flutter test path in test/README.md fails', () {
      write(
        'test/README.md',
        '```bash\nflutter test test/gone_test.dart\n```\n',
      );
      track();

      final result = check('--test-paths');

      expect(result.exitCode, 1, reason: '${result.stdout}${result.stderr}');
      expect(result.stderr, contains('test/README.md:2'));
    });

    test('--dart-define=NOT_A_KEY in CONTRIBUTING.md or CLAUDE.md fails', () {
      const body = '```bash\nflutter run --dart-define=NOT_A_KEY=1\n```\n';
      write('CONTRIBUTING.md', body);
      write('CLAUDE.md', body);
      track();

      final result = check('--dart-defines');

      expect(result.exitCode, 1, reason: '${result.stdout}${result.stderr}');
      expect(result.stderr, contains('CONTRIBUTING.md:2'));
      expect(result.stderr, contains('CLAUDE.md:2'));
    });

    test('untracked markdown is read, and gitignored markdown is not', () {
      write('.gitignore', 'ignored/\n');
      write('notes/new.md', '[x](gone.md)\n');
      write('ignored/local.md', '[y](also-gone.md)\n');

      final result = check('--links');

      expect(result.exitCode, 1, reason: '${result.stdout}${result.stderr}');
      expect(
        result.stderr,
        contains('notes/new.md:1: missing path -> gone.md'),
      );
      expect(result.stderr, isNot(contains('ignored/local.md')));
    });
  });
}
