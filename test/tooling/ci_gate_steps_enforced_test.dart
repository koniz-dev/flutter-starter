// The Quality gate's checking steps must be able to fail the job. Each of
// these edits used to leave every ci.yml test green while turning a step into
// a no-op: `continue-on-error: true` on analyze or test, analyze gated on
// `run == 'false'`, format without `--set-exit-if-changed`,
// `flutter analyze || true`, and `lib/.*` added to the docs-only path set.

@TestOn('!windows')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

/// The steps that decide whether the gate passes, by name.
const _gateSteps = [
  'Check generated code is up to date',
  'Verify formatting',
  'Analyze code',
  'Run tests (random order)',
  'Enforce minimum coverage',
  'Tracked files are unchanged',
];

/// A line running the step's check - flutter, dart or a repository script -
/// whose failure is then swallowed. A `|| true` inside a `$(grep ...)` that
/// only reads a log is fine.
final RegExp _swallowsFailure = RegExp(
  r'^\s*(flutter|dart|\./scripts/)\S*[^\n]*(\|\|\s*(true|:|exit 0)\b|;\s*true\s*$)',
  multiLine: true,
);

void main() {
  final workflow =
      loadYaml(File('.github/workflows/ci.yml').readAsStringSync()) as YamlMap;
  final job = (workflow['jobs'] as YamlMap)['quality'] as YamlMap;
  final steps = (job['steps'] as YamlList).cast<YamlMap>();

  YamlMap step(String name) => steps.firstWhere(
    (s) => s['name'] == name,
    orElse: () => throw StateError('ci.yml has no "$name" step'),
  );

  test('the job itself does not continue on error', () {
    expect(job['continue-on-error'], anyOf(isNull, isFalse));
  });

  for (final name in _gateSteps) {
    group(name, () {
      test('runs exactly when the scope says the full gate runs', () {
        expect(step(name)['if'], "steps.scope.outputs.run == 'true'");
      });

      test('does not continue on error', () {
        expect(step(name)['continue-on-error'], anyOf(isNull, isFalse));
      });

      test('does not swallow a failing exit status', () {
        final run = step(name)['run'] as String;
        expect(_swallowsFailure.hasMatch(run), isFalse, reason: run);
      });
    });
  }

  test('formatting fails on unformatted code instead of rewriting it', () {
    final run = step('Verify formatting')['run'] as String;
    expect(run, contains('dart format'));
    expect(run, contains('--set-exit-if-changed'));
    expect(run, contains('--output=none'));
  });

  test('analyze runs flutter analyze', () {
    expect((step('Analyze code')['run'] as String).trim(), 'flutter analyze');
  });

  group('the docs-only path set', () {
    final script = step('Decide the gate scope')['run'] as String;
    final block = RegExp(
      r'relevant="\$\(\n(.*?)\n\s*\)"',
      dotAll: true,
    ).firstMatch(script)?.group(1);

    /// The paths of [changed] the scope step counts as able to affect the
    /// gate, by running its own `relevant=` pipeline.
    Set<String> relevant(List<String> changed) {
      final result = Process.runSync('bash', [
        '-c',
        [
          r'changed="$1"',
          r'relevant="$(',
          block,
          ')"',
          r'printf "%s" "$relevant"',
        ].join('\n'),
        'scope',
        changed.join('\n'),
      ]);
      expect(result.exitCode, 0, reason: '${result.stderr}');
      return (result.stdout as String).split('\n').toSet()..remove('');
    }

    test('the scope step declares it', () {
      expect(block, isNotNull, reason: r'no relevant="$(...)" pipeline');
    });

    test('holds only markdown and non-Dart files under docs/', () {
      const code = [
        'lib/main.dart',
        'lib/l10n/app_en.arb',
        'test/widget_test.dart',
        'integration_test/app_test.dart',
        'tool/check_docs.dart',
        'pubspec.yaml',
        'analysis_options.yaml',
        '.github/workflows/ci.yml',
        'docs/example.dart',
      ];
      const inert = [
        'README.md',
        'lib/notes.md',
        'docs/guide.md',
        'docs/a.png',
      ];
      expect(relevant([...code, ...inert]), code.toSet());
    });
  });
}
