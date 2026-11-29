// A `strip:<tag> line` marker drops its whole line, so prose written after
// it on the same line goes too. CLAUDE.md once had a sentence whose first
// words followed a marker: every sample strip cut them, leaving
// "registration race, never a path exclusion." with no start, and kept a
// paragraph about the Strip check after the strip had deleted the workflow
// that posts it.
//
// Runs in the template tree and in every strip variant. With the strip tool
// present, the strip-tool removal is simulated on CLAUDE.md; once the tool has
// run, the file on disk is the result.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Matches a line marker followed by anything but more line markers, the
/// cell end of a table row and trailing space.
final RegExp _proseAfterLineMarker = RegExp(
  r'<!-- strip:[\w-]+ line -->'
  r'(?!(?:\s*<!-- strip:[\w-]+ line -->)*\s*\|?\s*$)',
);

/// Lines of [lines] that carry prose after a line marker, as `path:line`.
List<String> proseAfterLineMarkers(String path, List<String> lines) => [
  for (var i = 0; i < lines.length; i++)
    if (_proseAfterLineMarker.hasMatch(lines[i])) '$path:${i + 1}',
];

/// [lines] with every `strip-tool` region and marked line removed, as
/// `tool/strip_sample_features.dart` removes them when it deletes itself.
List<String> withoutStripToolProse(List<String> lines) {
  final kept = <String>[];
  var inBlock = false;
  for (final line in lines) {
    final trimmed = line.trim();
    if (trimmed == '<!-- strip:strip-tool start -->') {
      inBlock = true;
      continue;
    }
    if (trimmed == '<!-- strip:strip-tool end -->') {
      inBlock = false;
      continue;
    }
    if (inBlock || line.contains('<!-- strip:strip-tool line -->')) continue;
    kept.add(line);
  }
  return kept;
}

void main() {
  final toolPresent = File('tool/strip_sample_features.dart').existsSync();

  test('a line marker ends its line in every tracked markdown file', () {
    final files = Process.runSync('git', ['ls-files', '*.md']).stdout as String;
    final hits = <String>[
      for (final path in files.split('\n'))
        if (path.isNotEmpty && File(path).existsSync())
          ...proseAfterLineMarkers(path, File(path).readAsLinesSync()),
    ];
    expect(
      hits,
      isEmpty,
      reason:
          'A strip deletes the whole marked line, so text after the marker '
          'goes with it. Move it to its own line:\n${hits.join('\n')}',
    );
  });

  test('the check flags prose after a line marker, not a table cell end', () {
    expect(
      proseAfterLineMarkers('a.md', const [
        'Strip only. <!-- strip:strip-tool line --> Kept sentence.',
        '| row | cell <!-- strip:tasks line --> |',
        'Strip only. <!-- strip:bricks line -->',
        'Strip only. <!-- strip:bricks line --> <!-- strip:strip-tool line -->',
        '| row | cell <!-- strip:tasks line --> <!-- strip:bricks line --> |',
      ]),
      ['a.md:1'],
    );
  });

  test('CLAUDE.md names no Strip check once the strip tool is gone', () {
    final lines = File('CLAUDE.md').readAsLinesSync();
    final stripped = toolPresent ? withoutStripToolProse(lines) : lines;
    final mentions = [
      for (var i = 0; i < stripped.length; i++)
        if (RegExp(
          r'\bStrip\b|strip-smoke|strip_sample_features|tool/golden',
        ).hasMatch(stripped[i]))
          stripped[i],
    ];
    expect(mentions, isEmpty, reason: mentions.join('\n'));
  });
}
