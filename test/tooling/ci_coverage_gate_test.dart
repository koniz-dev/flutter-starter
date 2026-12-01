// The Quality gate enforces a total line coverage floor on every PR, counted by
// scripts/test/test_coverage.sh. The weekly coverage.yml removes generated and
// test-only files with `lcov --remove` before it measures; the per-PR gate
// must drop the same files, or the two report different numbers for the same
// tree and a floor tuned against one is wrong for the other.
@TestOn('mac-os || linux')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

/// The `- name: <name>` step body in [workflow], up to the next step.
String? _step(String workflow, String name) => RegExp(
  '- name: ${RegExp.escape(name)}\\n(.*?)(?=\\n      - name: |\\n\\S|\$)',
  dotAll: true,
).firstMatch(workflow)?.group(1);

/// The quoted globs coverage.yml passes to `lcov --remove`.
List<String> _lcovRemovePatterns() {
  final yml = File('.github/workflows/coverage.yml').readAsStringSync();
  final block = RegExp(
    r'lcov --remove coverage/lcov\.info.*?-o coverage/lcov\.info',
    dotAll: true,
  ).firstMatch(yml)?.group(0);
  if (block == null) return const [];
  return [for (final m in RegExp("'([^']+)'").allMatches(block)) m.group(1)!];
}

/// A `lib/`-rooted path that [glob] matches, e.g. `**/*.g.dart` ->
/// `lib/x.g.dart`, `**/generated/**` -> `lib/generated/x.dart`.
String _samplePath(String glob) {
  var path = glob.startsWith('**/') ? 'lib/${glob.substring(3)}' : glob;
  if (path.endsWith('/**')) {
    path = '${path.substring(0, path.length - 3)}/x.dart';
  }
  return path.replaceAll('*', 'x');
}

String _record(String path, {required bool covered}) => [
  'SF:$path',
  'DA:1,${covered ? 1 : 0}',
  'LF:1',
  'LH:${covered ? 1 : 0}',
  'end_of_record',
].join('\n');

void main() {
  final repo = Directory.current.path;
  final ci = File('.github/workflows/ci.yml').readAsStringSync();
  final tests = _step(ci, 'Run tests (random order)');
  final gate = _step(ci, 'Enforce minimum coverage');
  final workflow = loadYaml(ci) as YamlMap;
  final job = (workflow['jobs'] as YamlMap)['quality'] as YamlMap;
  final testRun =
      (job['steps'] as YamlList).cast<YamlMap>().singleWhere(
            (step) => step['name'] == 'Run tests (random order)',
          )['run']
          as String;

  for (final (seed, runnerExit, expected) in [
    ('123', 0, 0),
    ('0', 0, 1),
    ('0', 23, 23),
  ]) {
    test('CI runner seed $seed with exit $runnerExit returns $expected', () {
      final temporary = Directory.systemTemp.createTempSync('ci_seed_');
      addTearDown(() => temporary.deleteSync(recursive: true));
      final bin = Directory('${temporary.path}/bin')..createSync();
      final flutter = File('${bin.path}/flutter')
        ..writeAsStringSync(
          '#!/usr/bin/env bash\n'
          'echo "Shuffling test order with '
          '--test-randomize-ordering-seed=$seed"\n'
          'exit $runnerExit\n',
        );
      expect(Process.runSync('chmod', ['+x', flutter.path]).exitCode, 0);
      final result = Process.runSync(
        '/bin/bash',
        ['-c', testRun],
        environment: {
          'PATH': '${bin.path}:${Platform.environment['PATH']}',
          'RUNNER_TEMP': temporary.path,
          'GITHUB_STEP_SUMMARY': '${temporary.path}/summary.log',
        },
      );
      expect(
        result.exitCode,
        expected,
        reason: '${result.stdout}${result.stderr}',
      );
      expect(result.stdout, contains('Test order seed: $seed'));
      if (seed == '0') {
        expect(result.stdout, contains('Seed 0 disables shuffling'));
      }
    });
  }

  test('the Quality gate collects coverage while it runs the suite', () {
    expect(tests, isNotNull, reason: 'ci.yml has no "Run tests" step');
    expect(tests, contains('flutter test --coverage'));
    expect(
      RegExp(
        'flutter test --coverage --timeout=5m '
        r'--test-randomize-ordering-seed random\s*\\\s*\n\s*2>&1 \| tee',
      ).hasMatch(tests!),
      isTrue,
      reason: 'Keep the full-suite flags in step with the local --ci audit.',
    );
    expect(
      _step(ci, 'Import every library for coverage'),
      contains('run: dart run tool/coverage_helper.dart'),
    );
  });

  test('a coverage step fails the gate below a numeric floor', () {
    expect(gate, isNotNull, reason: 'ci.yml has no "Enforce minimum coverage"');
    expect(gate, contains('source scripts/test/quality_gate_config.sh'));
    final config = File('scripts/test/quality_gate_config.sh')
        .readAsStringSync();
    final floor = RegExp(
      r'readonly COVERAGE_MIN_TOTAL=(\d+(?:\.\d+)?)',
    ).firstMatch(config)?.group(1);
    expect(floor, isNotNull, reason: 'COVERAGE_MIN_TOTAL is not a number');
    expect(double.parse(floor!), inInclusiveRange(1, 100));
    expect(
      File('scripts/dev/audit_template.sh').readAsStringSync(),
      contains(r'source "$ROOT/scripts/test/quality_gate_config.sh"'),
    );
    expect(
      gate,
      contains(
        r'test_coverage.sh --no-test --min="$COVERAGE_MIN_TOTAL"',
      ),
    );
    // Actions runs bash with -e, so without set +e a failing check would
    // exit before reporting the figure and the annotation.
    expect(gate, contains('set +e'));
    expect(gate, contains(r'status=${PIPESTATUS[0]}'));
    expect(gate, contains('::error title=Coverage below minimum::'));
    expect(gate, contains(r'exit "$status"'));
    expect(gate, contains("if: steps.scope.outputs.run == 'true'"));
  });

  group('test_coverage.sh drops every file coverage.yml removes', () {
    final patterns = _lcovRemovePatterns();
    late Directory workdir;

    setUp(() {
      workdir = Directory.systemTemp.createTempSync('ci_coverage_gate');
      Directory('${workdir.path}/coverage').createSync();
    });

    tearDown(() => workdir.deleteSync(recursive: true));

    test('coverage.yml still lists its exclusions', () {
      expect(patterns, contains('**/*.g.dart'));
      expect(patterns, contains('**/*.freezed.dart'));
    });

    for (final glob in _lcovRemovePatterns()) {
      test(glob, () async {
        // One covered line that must stay, one uncovered line that must go.
        File('${workdir.path}/coverage/lcov.info').writeAsStringSync(
          '${_record('lib/kept.dart', covered: true)}\n'
          '${_record(_samplePath(glob), covered: false)}\n',
        );
        final result = await Process.run(
          'bash',
          ['$repo/scripts/test/test_coverage.sh', '--no-test', '--min=100'],
          workingDirectory: workdir.path,
        );
        final out = '${result.stdout}${result.stderr}';
        expect(
          out,
          contains('Total lines: 1'),
          reason: '${_samplePath(glob)} was counted:\n$out',
        );
        expect(result.exitCode, 0, reason: out);
      });
    }

    // The globs are anchored: `test/**` removes the root test/ only. A
    // lib/ file under a directory that happens to be named test/ is source
    // coverage.yml counts, so the script must count it too.
    for (final path in const [
      'lib/features/x/test/y.dart',
      'lib/core/test_mode/z.dart',
    ]) {
      test('keeps $path, which coverage.yml keeps', () async {
        File('${workdir.path}/coverage/lcov.info').writeAsStringSync(
          '${_record('lib/kept.dart', covered: true)}\n'
          '${_record(path, covered: true)}\n',
        );
        final result = await Process.run(
          'bash',
          ['$repo/scripts/test/test_coverage.sh', '--no-test', '--min=100'],
          workingDirectory: workdir.path,
        );
        final out = '${result.stdout}${result.stderr}';
        expect(
          out,
          contains('Total lines: 2'),
          reason: '$path was dropped:\n$out',
        );
      });
    }
  });
}
