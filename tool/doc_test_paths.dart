// Checker for documented `flutter test <path>` (or `dart test <path>`)
// commands that name no file.
//
// CONTRIBUTING told contributors to run
// `flutter test test/features/auth/domain/usecases/login_test.dart`; the file
// is `login_usecase_test.dart`, so the command failed for everyone who copied
// it, and nothing noticed.
//
// The rule: inside a fenced code block of any non-ignored markdown file (see
// `docCheckExclusions` in `doc_fences.dart`), every path argument
// of `flutter test` must exist as a file or directory. Backslash-continued
// lines are joined first. Flags are skipped, with the value of a flag that
// takes one (`--tags golden`, `-r expanded`). A path with a `:<line>` suffix
// is checked without it. Placeholders are not judged: anything containing
// `<`, `>`, `$`, `*` or `{`, or the conventional `path/to`.
//
// Run by `tool/check_docs.dart`.

import 'dart:io';

import 'doc_fences.dart';

/// One documented `flutter test` path that does not exist.
class MissingTestPath {
  /// Creates a problem record.
  const MissingTestPath(this.file, this.line, this.path);

  /// Path of the markdown file, relative to the repository root.
  final String file;

  /// 1-based line the command starts on.
  final int line;

  /// The path as written.
  final String path;

  @override
  String toString() =>
      '$file:$line: `flutter test $path` names no file or directory';
}

final RegExp _flutterTest = RegExp(r'\b(?:flutter|dart)\s+test\b(.*)');

/// Where an unquoted `#` starting a word opens a shell comment in [line],
/// or its length when none does.
int _commentStart(String line) {
  String? quote;
  for (var i = 0; i < line.length; i++) {
    final c = line[i];
    if (quote != null) {
      if (c == quote) quote = null;
    } else if (c == '"' || c == "'") {
      quote = c;
    } else if (c == '#' &&
        (i == 0 || line[i - 1] == ' ' || line[i - 1] == '\t')) {
      return i;
    }
  }
  return line.length;
}

/// The words of the first command in [line], quote-aware like a shell: a
/// quoted word keeps its spaces, `#`, `;` and `|`, and the command ends at
/// an unquoted `;`, `|`, `&&` or a `#` that starts a word (a comment).
List<String> _shellWords(String line) {
  final words = <String>[];
  final word = StringBuffer();
  var inWord = false;
  String? quote;
  void flush() {
    if (inWord) words.add(word.toString());
    word.clear();
    inWord = false;
  }

  for (var i = 0; i < line.length; i++) {
    final c = line[i];
    if (quote != null) {
      if (c == quote) {
        quote = null;
      } else {
        word.write(c);
      }
      continue;
    }
    if (c == '"' || c == "'") {
      quote = c;
      inWord = true;
    } else if (c == ' ' || c == '\t') {
      flush();
    } else if (c == ';' || c == '|' || (c == '#' && !inWord)) {
      break;
    } else if (c == '&' && i + 1 < line.length && line[i + 1] == '&') {
      break;
    } else {
      word.write(c);
      inWord = true;
    }
  }
  flush();
  return words;
}

/// `flutter test` flags whose value is the next argument.
const Set<String> _flagsWithValue = {
  '--tags',
  '-t',
  '--exclude-tags',
  '-x',
  '--plain-name',
  '--name',
  '-n',
  '--reporter',
  '-r',
  '--file-reporter',
  '--concurrency',
  '-j',
  '--coverage-path',
  '--platform',
  '-p',
  '--timeout',
  '--test-randomize-ordering-seed',
  '--dart-define',
  '--dart-define-from-file',
  '--flavor',
  '--device-id',
  '-d',
};

bool _isPlaceholder(String arg) =>
    arg.contains(RegExp(r'[<>$*{]')) || arg.contains('path/to');

/// The path arguments of one `flutter test` command line [rest] (what
/// follows `flutter test`).
List<String> testPathArguments(String rest) {
  final args = _shellWords(rest);
  final paths = <String>[];
  for (var i = 0; i < args.length; i++) {
    final arg = args[i];
    if (arg.startsWith('-')) {
      if (!arg.contains('=') && _flagsWithValue.contains(arg)) i++;
      continue;
    }
    if (_isPlaceholder(arg)) continue;
    paths.add(arg);
  }
  return paths;
}

/// Documented `flutter test` paths in markdown [source] that [exists] says
/// are missing, reported against [file].
List<MissingTestPath> findMissingTestPaths(
  String source,
  bool Function(String path) exists, {
  String file = '',
}) {
  final problems = <MissingTestPath>[];
  final lines = source.split('\n');
  final fences = FenceTracker();

  for (var i = 0; i < lines.length; i++) {
    if (fences.isFence(lines[i]) || !fences.inFence) continue;

    // Join a backslash-continued command onto one line.
    final start = i;
    var line = lines[i];
    // Never across a fence: a block whose last line ends in `\` (ASCII art,
    // say) swallowed its closing fence, and every fence after it flipped.
    while (line.trimRight().endsWith(r'\') &&
        i + 1 < lines.length &&
        !fenceLike.hasMatch(lines[i + 1])) {
      final trimmed = line.trimRight();
      line = '${trimmed.substring(0, trimmed.length - 1)} ${lines[++i]}';
    }

    // A trailing shell comment describes the command before it
    // (`check_docs.dart --test-paths  # flutter test paths only`); a line
    // that is all comment may still show a command, so it is read.
    final code = line.trimLeft().startsWith('#')
        ? line
        : line.substring(0, _commentStart(line));
    for (final match in _flutterTest.allMatches(code)) {
      for (final path in testPathArguments(match.group(1)!)) {
        if (!exists(path.split(':').first)) {
          problems.add(MissingTestPath(file, start + 1, path));
        }
      }
    }
  }
  return problems;
}

/// Markdown files the rule covers: every non-ignored `*.md` but
/// [docCheckExclusions].
List<File> testPathFiles(Directory root) => docMarkdownFiles(root);

/// Runs the rule over [root] and prints a summary; returns the problem count.
int checkTestPaths(Directory root) {
  bool exists(String path) =>
      File('${root.path}/$path').existsSync() ||
      Directory('${root.path}/$path').existsSync();

  final files = testPathFiles(root);
  final problems = <MissingTestPath>[
    for (final file in files)
      ...findMissingTestPaths(
        file.readAsStringSync(),
        exists,
        file: file.path.substring(root.path.length + 1),
      ),
  ]..forEach(stderr.writeln);
  stdout.writeln(
    'test paths: scanned ${files.length} file(s); ${problems.length} missing',
  );
  return problems.length;
}
