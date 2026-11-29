// Fenced code blocks in markdown, opened and closed by CommonMark's rules for
// the fence itself.
//
// The docs scanners toggled their "inside a fence" state on every line that
// started with three backticks or tildes. A ``` line inside a `~~~` block, or
// inside a four-backtick block, flipped them, and every command after it was
// read as prose and every paragraph as a command.
//
// Indentation is not modelled: a fence inside a list item is indented by the
// item's content, which only a full CommonMark parser could measure, so any
// indent is accepted.
//
// Also decides which markdown files the checks read: `docMarkdownFiles`.

import 'dart:io';

/// A line that looks like a fence: three or more backticks or tildes.
final RegExp fenceLike = RegExp(r'^\s*(`{3,}|~{3,})');

final RegExp _closing = RegExp(r'^\s*(`{3,}|~{3,})\s*$');

/// Follows the fences of one markdown file, line by line.
///
/// A fence closes only on a line of the opening character, at least as long
/// as the opening run, with nothing else on it.
class FenceTracker {
  String? _open;

  /// Whether the last line fed to [isFence] left a fence open.
  bool get inFence => _open != null;

  /// Feeds [line]: whether it opens or closes a fence, and so is not content.
  bool isFence(String line) {
    final open = _open;
    if (open == null) {
      final match = fenceLike.firstMatch(line);
      if (match == null) return false;
      final run = match.group(1)!;
      // A backtick fence's info string cannot hold a backtick: "```dart```"
      // is inline code, not a fence.
      if (run[0] == '`' && line.substring(match.end).contains('`')) {
        return false;
      }
      _open = run;
      return true;
    }
    final run = _closing.firstMatch(line)?.group(1);
    if (run == null || run[0] != open[0] || run.length < open.length) {
      return false;
    }
    _open = null;
    return true;
  }
}

// ===========================================================================
// Which markdown the checks read
// ===========================================================================

/// Markdown the link, `--dart-define` and `flutter test` path checks skip,
/// as repository-relative paths; an entry ending in `/` covers a directory.
///
/// Each check used to keep its own list of roots, and every list missed
/// something: `ios/**/README.md` and `.github/*.md` links, `test/README.md`
/// test paths, `--dart-define` keys in CONTRIBUTING.md and CLAUDE.md. So
/// the checks read every non-ignored `*.md` and name what they skip here.
///
/// Nothing is skipped today. Add an entry only with a comment saying why the
/// file cannot meet the checks.
const List<String> docCheckExclusions = <String>[];

/// Directory names never walked outside a Git checkout.
const Set<String> _walkSkips = {
  '.dart_tool',
  '.git',
  '.idea',
  '.symlinks',
  'Pods',
  'build',
  'ephemeral',
  'node_modules',
};

/// Every markdown file the doc checks read: each `*.md` under [root] that
/// Git tracks or that is new and not ignored, minus [docCheckExclusions],
/// sorted by path. A doc not yet staged is checked like a committed one,
/// and a `.gitignore`d one is not.
///
/// Outside a Git checkout - the checks' own fixture directories - or with no
/// `git` on the PATH, every `*.md` found by walking [root] stands in.
List<File> docMarkdownFiles(Directory root) {
  ProcessResult? listed;
  try {
    listed = Process.runSync('git', [
      'ls-files',
      '-z',
      '--cached',
      '--others',
      '--exclude-standard',
      '--',
      '*.md',
    ], workingDirectory: root.path);
  } on ProcessException {
    listed = null;
  }
  final List<String> relative;
  if (listed != null && listed.exitCode == 0) {
    relative = (listed.stdout as String)
        .split('\x00')
        .where((p) => p.isNotEmpty)
        .toSet()
        .toList();
  } else {
    relative = <String>[];
    void walk(Directory dir, String prefix) {
      for (final entity in dir.listSync(followLinks: false)) {
        final name = entity.uri.pathSegments.lastWhere((s) => s.isNotEmpty);
        if (entity is Directory) {
          if (!_walkSkips.contains(name)) walk(entity, '$prefix$name/');
        } else if (entity is File && name.endsWith('.md')) {
          relative.add('$prefix$name');
        }
      }
    }

    walk(root, '');
  }
  bool excluded(String path) => docCheckExclusions.any(
    (e) => e.endsWith('/') ? path.startsWith(e) : path == e,
  );
  return [
      for (final path in relative)
        if (!excluded(path)) File('${root.path}/$path'),
    ].where((f) => f.existsSync()).toList()
    ..sort((a, b) => a.path.compareTo(b.path));
}
