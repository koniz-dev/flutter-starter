// The strip's markdown markers: every tag is validated before anything is
// deleted, and a strip removes only the tags it was asked to.
// Runs the tool in a scratch directory with
// `--keep-samples`, the one mode that touches nothing but markdown and the
// Mason bricks.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The repository's package config: `dart <file>` with it skips `dart run`'s
/// build-hook step, whose native-asset bundling crashed when several tests
/// ran it at once.
final String _packages = File(
  '.dart_tool/package_config.json',
).absolute.path;

void main() {
  final tool = File('tool/strip_sample_features.dart').absolute.path;
  late Directory fixture;

  setUp(() {
    fixture = Directory.systemTemp.createTempSync('strip_markers_');
    // The tool refuses to run anywhere but a project root.
    File('${fixture.path}/pubspec.yaml').writeAsStringSync('name: fixture\n');
    File('${fixture.path}/tool/strip_sample_features.dart')
      ..createSync(recursive: true)
      ..writeAsStringSync('// placeholder\n');
  });
  tearDown(() => fixture.deleteSync(recursive: true));

  File doc(String body) => File('${fixture.path}/docs/a.md')
    ..parent.createSync(recursive: true)
    ..writeAsStringSync(body);

  ProcessResult strip({bool removeBricks = false}) => Process.runSync('dart', [
    '--packages=$_packages',
    tool,
    '--apply',
    '--force',
    '--keep-samples',
    if (removeBricks) '--remove-bricks',
  ], workingDirectory: fixture.path);

  test('an unclosed sample marker aborts before anything is deleted', () {
    const body = '# Doc\n\n<!-- strip:tasks start -->\ntasks prose\n';
    final file = doc(body);

    final result = strip();

    expect(result.exitCode, 2, reason: '${result.stdout}${result.stderr}');
    expect(result.stderr, contains('tasks start marker is never closed'));
    expect(file.readAsStringSync(), body);
  });

  test('a sample end marker with no start aborts too', () {
    doc('# Doc\n\n<!-- strip:feature-flags end -->\n');

    final result = strip();

    expect(result.exitCode, 2);
    expect(result.stderr, contains('feature-flags end marker with no start'));
  });

  test('a line marker drops only its line, and only for a stripped tag', () {
    final file = doc('''
# Doc

| a | b |
| - | - |
| bricks row | x <!-- strip:bricks line --> |
| tasks row | y <!-- strip:tasks line --> |
| kept row | z |

<!-- strip:feature-flags start -->
flags prose
<!-- strip:feature-flags end -->
''');

    final result = strip(removeBricks: true);

    expect(result.exitCode, 0, reason: '${result.stdout}${result.stderr}');
    final out = file.readAsStringSync();
    expect(out, isNot(contains('bricks row')));
    // --keep-samples keeps both samples, so their marked prose stays.
    expect(out, contains('tasks row'));
    expect(out, contains('flags prose'));
    expect(out, contains('kept row'));
  });

  group('--remove-bricks', () {
    const body = '''
# Doc

<!-- strip:bricks start -->
See [bricks](bricks/README.md).
<!-- strip:bricks end -->

| a | b |
| - | - |
| bricks row | [x](bricks/) <!-- strip:bricks line --> |
| kept row | z |
''';

    void seedBricks() {
      File('${fixture.path}/bricks/README.md')
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('# Bricks\n');
      File('${fixture.path}/mason.yaml').writeAsStringSync('bricks:\n');
    }

    // Without the bricks, the mason dev_dependency, the brick tests (which
    // then only skip) and the bricks' ignore and exclude entries were left
    // behind. Seeded from this repository's own files, so a change to their
    // wording that the strip no longer matches fails here.
    test('also removes the brick tests and the bricks-only configuration', () {
      seedBricks();
      for (final name in [
        'pubspec.yaml',
        '.gitignore',
        'analysis_options.yaml',
      ]) {
        File('${fixture.path}/$name').writeAsStringSync(
          File(name).readAsStringSync(),
        );
      }
      final brickTest = File(
        '${fixture.path}/test/tooling/setup_brick_log_test.dart',
      )..createSync(recursive: true);
      final masonStateTest = File(
        '${fixture.path}/test/tooling/mason_state_ignored_test.dart',
      )..createSync(recursive: true);

      final result = strip(removeBricks: true);

      expect(result.exitCode, 0, reason: '${result.stdout}${result.stderr}');
      expect(brickTest.existsSync(), isFalse);
      expect(masonStateTest.existsSync(), isFalse);
      final pubspec = File('${fixture.path}/pubspec.yaml').readAsStringSync();
      expect(pubspec, isNot(contains('mason')));
      expect(pubspec, contains('mocktail:'), reason: 'neighbours are kept');
      final ignore = File('${fixture.path}/.gitignore').readAsStringSync();
      expect(ignore, isNot(contains('bricks/')));
      expect(ignore, isNot(contains('mason')));
      expect(ignore, contains('.dart_tool/'));
      final options = File(
        '${fixture.path}/analysis_options.yaml',
      ).readAsStringSync();
      expect(options, isNot(contains('bricks/')));
      expect(options, contains('very_good_analysis'));
    });

    test('removes the mason dev_dependency from a CRLF pubspec too', () {
      seedBricks();
      final pubspecFile = File('${fixture.path}/pubspec.yaml')
        ..writeAsStringSync(
          File('pubspec.yaml').readAsStringSync().replaceAll('\n', '\r\n'),
        );

      final result = strip(removeBricks: true);

      expect(result.exitCode, 0, reason: '${result.stdout}${result.stderr}');
      final pubspec = pubspecFile.readAsStringSync();
      expect(pubspec, isNot(contains('mason')));
      expect(pubspec, contains('mocktail:'));
      expect(
        pubspec.replaceAll('\r\n', ''),
        isNot(contains('\n')),
        reason: 'line endings stay CRLF',
      );
    });

    test('deletes bricks/ and mason.yaml, and the prose linking to them', () {
      seedBricks();
      final file = doc(body);

      final result = strip(removeBricks: true);

      expect(result.exitCode, 0, reason: '${result.stdout}${result.stderr}');
      expect(Directory('${fixture.path}/bricks').existsSync(), isFalse);
      expect(File('${fixture.path}/mason.yaml').existsSync(), isFalse);
      final out = file.readAsStringSync();
      expect(out, isNot(contains('bricks')));
      expect(out, contains('kept row'));
    });

    test('without the flag, bricks and their prose stay', () {
      seedBricks();
      final file = doc(body);

      expect(strip().exitCode, 0);
      expect(Directory('${fixture.path}/bricks').existsSync(), isTrue);
      expect(File('${fixture.path}/mason.yaml').existsSync(), isTrue);
      expect(file.readAsStringSync(), body);
    });
  });
}
