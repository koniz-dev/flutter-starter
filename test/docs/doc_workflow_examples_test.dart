// GitHub Actions examples in the docs must run on this repository's tooling.
//
// The security guide's CI example pinned `flutter-version: '3.24.0'`, whose
// Dart SDK is below pubspec.yaml's `sdk:` constraint so `pub get` failed, and
// used `actions/upload-artifact@v3`, which GitHub has retired. This compares
// every `uses: owner/action@...` in a fenced block of README.md,
// CONTRIBUTING.md or docs/ with the major .github/workflows/ uses for the same
// action. Documented SDK pins must match the tested version source; stale
// versions must not quietly fall below the package's SDK constraints.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/doc_fences.dart';

/// `uses: owner/action@vN...` or, pinned, `uses: owner/action@<sha> # vN...`.
final RegExp _uses = RegExp(
  r'uses:\s*([\w.-]+/[\w.-]+)@(?:(v\d+)\S*|[0-9a-f]{40}\s+#\s+(v\d+)\S*)',
);

/// The major a [_uses] match names: its tag, or the release in its comment.
String _major(RegExpMatch m) => (m.group(2) ?? m.group(3))!;
List<File> _docs() => [
  for (final name in const ['README.md', 'CONTRIBUTING.md'])
    if (File(name).existsSync()) File(name),
  ...Directory('docs')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.md')),
];

/// `(line, text)` of every line inside a fenced block of [source].
Iterable<(int, String)> _fencedLines(String source) sync* {
  final fences = FenceTracker();
  final lines = source.split('\n');
  for (var i = 0; i < lines.length; i++) {
    if (fences.isFence(lines[i])) continue;
    if (fences.inFence) yield (i + 1, lines[i]);
  }
}

void main() {
  test('a fence nested in a longer fence does not end it', () {
    const source = '''
````markdown
```yaml
- uses: inner/action@v1
```
- uses: still/fenced@v2
````
prose uses: not/fenced@v3
''';
    // The inner fence lines are content of the outer block.
    expect(_fencedLines(source).map((l) => l.$2), [
      '```yaml',
      '- uses: inner/action@v1',
      '```',
      '- uses: still/fenced@v2',
    ]);
  });

  final workflowMajors = <String, Set<String>>{};
  for (final f
      in Directory('.github')
          .listSync(recursive: true)
          .whereType<File>()
          .where(
            (f) => f.path.endsWith('.yml') || f.path.endsWith('.yaml'),
          )) {
    for (final m in _uses.allMatches(f.readAsStringSync())) {
      (workflowMajors[m.group(1)!] ??= {}).add(_major(m));
    }
  }

  test('criterion 1: documented actions use the majors the workflows use', () {
    expect(workflowMajors, isNotEmpty);
    final problems = <String>[];
    for (final doc in _docs()) {
      for (final (line, text) in _fencedLines(doc.readAsStringSync())) {
        for (final m in _uses.allMatches(text)) {
          final used = workflowMajors[m.group(1)!];
          if (used != null && !used.contains(_major(m))) {
            problems.add(
              '${doc.path}:$line: ${m.group(1)}@${_major(m)}, workflows use '
              '${used.join(', ')}',
            );
          }
        }
      }
    }
    expect(problems, isEmpty, reason: problems.join('\n'));
  });

  test('documented Flutter versions match the tested SDK source', () {
    final tested = File('.github/flutter-version').readAsStringSync().trim();
    final problems = <String>[];
    for (final doc in _docs()) {
      final lines = _fencedLines(doc.readAsStringSync()).toList();
      for (var i = 0; i < lines.length; i++) {
        final (line, text) = lines[i];
        final pin = RegExp(r'''^\s*flutter-version:\s*['"]?([^'"\s]+)''')
            .firstMatch(text);
        if (pin != null && pin.group(1) != tested) {
          problems.add('${doc.path}:$line: expected tested Flutter $tested');
        }
        if (text.contains('uses: subosito/flutter-action@')) {
          final following = lines
              .skip(i + 1)
              .takeWhile(
                (l) => !l.$2.trimLeft().startsWith('- '),
              );
          if (!following.any((l) => l.$2.contains('flutter-version:'))) {
            problems.add(
              '${doc.path}:$line: use the shared tested setup action',
            );
          }
        }
      }
    }
    expect(problems, isEmpty, reason: problems.join('\n'));
  });
}
