@TestOn('mac-os || linux')
// Executable fixtures need a shebang on the first line.
// ignore_for_file: leading_newlines_in_multiline_strings
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _dart = r'''#!/usr/bin/env bash
printf 'dart' >> "$AUDIT_CALLS"
printf ' <%s>' "$@" >> "$AUDIT_CALLS"
printf '\n' >> "$AUDIT_CALLS"
case "$*" in
  'run build_runner build -d')
    if [ "${AUDIT_STUB_CODEGEN_DRIFT:-0}" = 1 ]; then
      echo '// regenerated' >> lib/probe.g.dart
    fi
    ;;
  'run tool/coverage_helper.dart')
    echo '// generated helper' > test/coverage_helper_test.dart
    exit "${AUDIT_STUB_HELPER_EXIT:-0}"
    ;;
esac
''';

const _flutter = r'''#!/usr/bin/env bash
printf 'flutter' >> "$AUDIT_CALLS"
printf ' <%s>' "$@" >> "$AUDIT_CALLS"
printf '\n' >> "$AUDIT_CALLS"
case "$1" in
  pub)
    if [ "${AUDIT_STUB_PUB_DRIFT:-0}" = 1 ]; then
      echo 'dependency drift' >> tracked.txt
    fi
    ;;
  analyze) exit "${AUDIT_STUB_ANALYZE_EXIT:-0}" ;;
  test)
    printf '%s\0' "$@" > "$AUDIT_TEST_ARGS"
    seed=''
    while [ "$#" -gt 0 ]; do
      if [ "$1" = --test-randomize-ordering-seed ]; then
        seed="$2"
        break
      fi
      shift
    done
    if [ "$seed" = random ]; then seed=123456789; fi
    seed="${AUDIT_STUB_REPORTED_SEED:-$seed}"
    if [ -n "$seed" ]; then
      echo "Shuffling test order with --test-randomize-ordering-seed=$seed"
    fi
    mkdir -p coverage
    printf 'SF:lib/probe.dart\nDA:1,%s\nDA:2,%s\nend_of_record\n' \
      "${AUDIT_STUB_COVERED:-1}" \
      "${AUDIT_STUB_SECOND_COVERED:-${AUDIT_STUB_COVERED:-1}}" > coverage/lcov.info
    if [ "${AUDIT_STUB_TEST_DRIFT:-0}" = 1 ]; then
      echo 'test mutation' >> tracked.txt
    fi
    exit "${AUDIT_STUB_TEST_EXIT:-0}"
    ;;
esac
''';

void main() {
  final source = Directory.current.path;
  late Directory temporary;
  late Directory root;
  late Directory bin;

  ProcessResult git(List<String> args) => Process.runSync(
    'git',
    ['-c', 'core.hooksPath=/dev/null', ...args],
    workingDirectory: root.path,
  );

  ProcessResult run(
    List<String> args, {
    Map<String, String> environment = const {},
  }) => Process.runSync(
    '/bin/bash',
    ['scripts/dev/audit_template.sh', ...args],
    workingDirectory: root.path,
    environment: {
      'PATH': '${bin.path}:${Platform.environment['PATH']}',
      'AUDIT_SKIP_CODEGEN': '',
      'AUDIT_CALLS': '${temporary.path}/calls.log',
      'AUDIT_TEST_ARGS': '${temporary.path}/test-args',
      ...environment,
    },
  );

  String output(ProcessResult result) => '${result.stdout}${result.stderr}';
  String calls() => File('${temporary.path}/calls.log').readAsStringSync();
  bool helperExists() =>
      File('${root.path}/test/coverage_helper_test.dart').existsSync();

  setUp(() {
    temporary = Directory.systemTemp.createTempSync('audit_ci_');
    root = Directory('${temporary.path}/repo')..createSync();
    bin = Directory('${temporary.path}/bin')..createSync();
    for (final (name, contents) in [('dart', _dart), ('flutter', _flutter)]) {
      final path = '${bin.path}/$name';
      File(path).writeAsStringSync(contents);
      expect(Process.runSync('chmod', ['+x', path]).exitCode, 0);
    }
    for (final path in [
      'scripts/dev/audit_template.sh',
      'scripts/dev/format_dart.sh',
      'scripts/test/quality_gate_config.sh',
      'scripts/test/test_coverage.sh',
      'scripts/test/calculate_layer_coverage.sh',
    ]) {
      final target = File('${root.path}/$path');
      target.parent.createSync(recursive: true);
      File('$source/$path').copySync(target.path);
      expect(Process.runSync('chmod', ['+x', target.path]).exitCode, 0);
    }
    Directory('${root.path}/test').createSync();
    Directory('${root.path}/lib').createSync();
    File('${root.path}/lib/probe.g.dart').writeAsStringSync('// original\n');
    File('${root.path}/pubspec.yaml').writeAsStringSync('name: fixture\n');
    File('${root.path}/tracked.txt').writeAsStringSync('original\n');
    File('${root.path}/.gitignore').writeAsStringSync(
      'coverage/\ntest/coverage_helper_test.dart\n',
    );
    expect(git(['init', '-q']).exitCode, 0);
    expect(git(['add', '.']).exitCode, 0);
    expect(
      git([
        '-c',
        'user.name=Audit fixture',
        '-c',
        'user.email=audit@reserved.test',
        '-c',
        'commit.gpgsign=false',
        'commit',
        '-qm',
        'fixture',
      ]).exitCode,
      0,
    );
  });
  tearDown(() => temporary.deleteSync(recursive: true));

  test('full mode collects all libraries, gates coverage and reports seed', () {
    final result = run(['--ci']);
    expect(result.exitCode, 0, reason: output(result));
    final recorded = calls();
    expect(recorded, contains('flutter <pub> <get>'));
    expect(recorded, contains('dart <run> <build_runner> <build> <-d>'));
    expect(recorded, contains('dart <run> <tool/coverage_helper.dart>'));
    expect(
      File('${temporary.path}/test-args').readAsStringSync().split('\x00'),
      [
        'test',
        '--coverage',
        '--timeout=5m',
        '--test-randomize-ordering-seed',
        'random',
        '',
      ],
    );
    expect(output(result), contains('Coverage: 100.00%'));
    expect(output(result), contains('--ci --seed 123456789'));
    expect(helperExists(), isFalse);
    expect(git(['status', '--porcelain', '--untracked-files=no']).stdout, '');
  });

  test('an explicit seed is passed to the runner and can be reproduced', () {
    final result = run(['--ci', '--seed', '4294967295']);
    expect(result.exitCode, 0, reason: output(result));
    expect(calls(), contains('<--test-randomize-ordering-seed> <4294967295>'));
    expect(output(result), contains('--ci --seed 4294967295'));
  });

  for (final (runnerExit, expected) in [('0', 1), ('23', 23)]) {
    test('reported seed zero cannot pass (runner exit $runnerExit)', () {
      final result = run(
        ['--ci'],
        environment: {
          'AUDIT_STUB_REPORTED_SEED': '0',
          'AUDIT_STUB_TEST_EXIT': runnerExit,
        },
      );
      expect(result.exitCode, expected, reason: output(result));
      expect(output(result), contains('Seed 0 disables shuffling'));
      expect(output(result), isNot(contains('==> total line coverage')));
      expect(helperExists(), isFalse);
    });
  }

  test('a failed test preserves its exit code across tee and cleans up', () {
    final result = run(['--ci'], environment: {'AUDIT_STUB_TEST_EXIT': '23'});
    expect(result.exitCode, 23, reason: output(result));
    expect(output(result), contains('--ci --seed 123456789'));
    expect(output(result), isNot(contains('==> total line coverage')));
    expect(helperExists(), isFalse);
  });

  test('coverage below the shared floor fails even with an env override', () {
    final result = run(
      ['--ci'],
      environment: {'AUDIT_STUB_COVERED': '0', 'COVERAGE_MIN_TOTAL': '0'},
    );
    expect(result.exitCode, isNot(0), reason: output(result));
    expect(output(result), contains('below minimum threshold'));
    expect(helperExists(), isFalse);
  });

  for (final (floor, passes) in [('25', true), ('75', false)]) {
    test('changing the shared floor to $floor changes the gate decision', () {
      final config = File('${root.path}/scripts/test/quality_gate_config.sh');
      config.writeAsStringSync(
        config.readAsStringSync().replaceFirst(
          RegExp('readonly COVERAGE_MIN_TOTAL=[0-9.]+'),
          'readonly COVERAGE_MIN_TOTAL=$floor',
        ),
      );
      expect(git(['add', 'scripts/test/quality_gate_config.sh']).exitCode, 0);
      expect(
        git([
          '-c',
          'user.name=Audit fixture',
          '-c',
          'user.email=audit@reserved.test',
          '-c',
          'commit.gpgsign=false',
          'commit',
          '--allow-empty',
          '-qm',
          'change floor',
        ]).exitCode,
        0,
      );
      final result = run(
        ['--ci'],
        environment: {'AUDIT_STUB_SECOND_COVERED': '0'},
      );
      expect(result.exitCode == 0, passes, reason: output(result));
      expect(output(result), contains('Coverage: 50.00%'));
      expect(helperExists(), isFalse);
    });
  }

  for (final (name, environment) in [
    ('pub get', {'AUDIT_STUB_PUB_DRIFT': '1'}),
    ('tests', {'AUDIT_STUB_TEST_DRIFT': '1'}),
  ]) {
    test('tracked changes from $name fail the full gate', () {
      final result = run(['--ci'], environment: environment);
      expect(result.exitCode, isNot(0), reason: output(result));
      expect(output(result), contains('unchanged tracked files'));
      expect(output(result), contains('tracked.txt'));
      expect(helperExists(), isFalse);
      if (name == 'pub get') {
        expect(calls(), isNot(contains('flutter <test>')));
      }
    });
  }

  for (final staged in [false, true]) {
    test('an initially ${staged ? 'staged' : 'unstaged'} edit is refused', () {
      File('${root.path}/tracked.txt').writeAsStringSync('edit\n');
      if (staged) expect(git(['add', 'tracked.txt']).exitCode, 0);
      final result = run(['--ci']);
      expect(result.exitCode, isNot(0), reason: output(result));
      expect(output(result), contains('unchanged tracked files'));
      expect(File('${temporary.path}/calls.log').existsSync(), isFalse);
    });
  }

  test('codegen drift fails before tests', () {
    final result = run(
      ['--ci'],
      environment: {'AUDIT_STUB_CODEGEN_DRIFT': '1'},
    );
    expect(result.exitCode, isNot(0), reason: output(result));
    expect(output(result), contains('build_runner rewrote generated files'));
    expect(calls(), isNot(contains('flutter <test>')));
  });

  test('a failed analyzer cannot reach tests', () {
    final result = run(
      ['--ci'],
      environment: {'AUDIT_STUB_ANALYZE_EXIT': '17'},
    );
    expect(result.exitCode, 17, reason: output(result));
    expect(calls(), isNot(contains('flutter <test>')));
  });

  test('a partially generated helper is removed on generation failure', () {
    final result = run(['--ci'], environment: {'AUDIT_STUB_HELPER_EXIT': '19'});
    expect(result.exitCode, 19, reason: output(result));
    expect(helperExists(), isFalse);
    expect(calls(), isNot(contains('flutter <test>')));
  });

  test('full mode refuses the default-only codegen bypass', () {
    final result = run(['--ci'], environment: {'AUDIT_SKIP_CODEGEN': '1'});
    expect(result.exitCode, 2, reason: output(result));
    expect(output(result), contains('unset AUDIT_SKIP_CODEGEN'));
    expect(File('${temporary.path}/calls.log').existsSync(), isFalse);
  });

  for (final args in [
    ['--ci', '--seed'],
    ['--ci', '--seed', '-1'],
    ['--ci', '--seed', '0'],
    ['--ci', '--seed', '4294967296'],
    ['--ci', '--seed', '1.5'],
    ['--ci', '--seed', 'oops'],
    ['--ci', 'test/core'],
  ]) {
    test('invalid full-mode arguments are refused: $args', () {
      final result = run(args);
      expect(result.exitCode, 2, reason: output(result));
      expect(File('${temporary.path}/calls.log').existsSync(), isFalse);
    });
  }

  test('default mode preserves argument boundaries and codegen opt-out', () {
    final result = run(
      ['--plain-name', 'a test with spaces', '--timeout=2m'],
      environment: {'AUDIT_SKIP_CODEGEN': '1'},
    );
    expect(result.exitCode, 0, reason: output(result));
    expect(
      File('${temporary.path}/test-args').readAsStringSync().split('\x00'),
      ['test', '--plain-name', 'a test with spaces', '--timeout=2m', ''],
    );
    expect(calls(), isNot(contains('flutter <pub>')));
    expect(calls(), isNot(contains('build_runner')));
    expect(calls(), isNot(contains('tool/coverage_helper.dart')));
  });

  test('default mode still propagates a failed test', () {
    final result = run([], environment: {'AUDIT_STUB_TEST_EXIT': '29'});
    expect(result.exitCode, 29, reason: output(result));
  });
}
