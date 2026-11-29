// CLAUDE.md's "Which checks a PR gets" table must match the workflows.
//
// Sessions read that table to decide which checks to wait for before merging,
// and nothing gates a merge on this repository. It drifted three ways: the
// Docs check row missed trigger paths, a fifth PR workflow (build.yml's JDK 25
// job) had no row, and the Strip count stayed at x3 after a fourth variant.
// These tests read the workflows' real
// `pull_request` triggers and fail on any disagreement.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

/// [workflow]'s `on:` triggers, whichever form it is written in: a single
/// event (`on: push`), a list (`on: [push, pull_request]`) or a map.
Map<String, Object?> _triggers(YamlMap workflow) => switch (workflow['on']) {
  final String event => {event: null},
  final YamlList events => {for (final e in events) e as String: null},
  final YamlMap events => {
    for (final e in events.entries) e.key as String: e.value,
  },
  _ => const {},
};

/// Whether [workflow] runs on pull requests.
bool _runsOnPullRequests(YamlMap workflow) =>
    _triggers(workflow).containsKey('pull_request');

/// The `paths:` filter under `pull_request:`, or empty when unfiltered.
List<String> _pullRequestPaths(YamlMap workflow) {
  final pr = _triggers(workflow)['pull_request'];
  if (pr is! YamlMap || pr['paths'] is! YamlList) return const [];
  return [for (final path in pr['paths'] as YamlList) path as String];
}

/// Every check name [workflow]'s jobs can post: each job's `name:` (its id
/// when it has none), once per value of a matrix key it interpolates, and
/// once with that key as a `<key>` placeholder, as the table writes it.
Set<String> _checkNames(YamlMap workflow) {
  final names = <String>{};
  final jobs = workflow['jobs'] as YamlMap;
  for (final MapEntry(:key, :value) in jobs.entries) {
    final job = value as YamlMap;
    final name = (job['name'] ?? key) as String;
    final matrixRef = RegExp(r'\$\{\{\s*matrix\.(\w+)\s*\}\}');
    final match = matrixRef.firstMatch(name);
    if (match == null) {
      names.add(name);
      continue;
    }
    final axis = match.group(1)!;
    names.add(name.replaceAll(matrixRef, '<$axis>'));
    final matrix = (job['strategy'] as YamlMap?)?['matrix'] as YamlMap?;
    final values = <Object?>[
      if (matrix?[axis] case final YamlList list) ...list,
      if (matrix?['include'] case final YamlList include)
        for (final entry in include) (entry as YamlMap)[axis],
    ];
    for (final v in values.whereType<Object>()) {
      names.add(name.replaceAll(matrixRef, '$v'));
    }
  }
  return names;
}

/// The comma-separated names of a row's check-name cell, backticks removed.
/// A name may carry a parenthesised note (`Workflow lint (actionlint +
/// shellcheck)`); a comma inside one does not split it.
List<String> _cellNames(String cell) {
  final names = <String>[];
  var depth = 0;
  var current = StringBuffer();
  for (final char in cell.replaceAll('`', '').split('')) {
    if (char == '(') depth++;
    if (char == ')') depth--;
    if (char == ',' && depth == 0) {
      names.add(current.toString().trim());
      current = StringBuffer();
    } else {
      current.write(char);
    }
  }
  names.add(current.toString().trim());
  return names.where((n) => n.isNotEmpty).toList();
}

/// Whether [cellName] is [checkName], alone or followed by a note.
bool _names(String cellName, String checkName) =>
    cellName == checkName || cellName.startsWith('$checkName (');

void main() {
  final workflows = {
    for (final f
        in Directory('.github/workflows').listSync().whereType<File>().where(
          (f) => f.path.endsWith('.yml'),
        ))
      f.uri.pathSegments.last: loadYaml(f.readAsStringSync()) as YamlMap,
  };
  final prWorkflows = {
    for (final MapEntry(key: name, value: workflow) in workflows.entries)
      if (_runsOnPullRequests(workflow)) name,
  };

  final claude = File('CLAUDE.md').readAsStringSync();
  final start = claude.indexOf('### Which checks a PR gets');
  // The section runs to the next heading of any level.
  final end = start < 0 ? -1 : claude.indexOf(RegExp(r'\n#{2,3} '), start + 4);
  final section = start < 0
      ? ''
      : claude.substring(start, end < 0 ? claude.length : end);
  final rows = {
    for (final m in RegExp(
      r'^\| \[`([\w.-]+\.yml)`\]\(\.github/workflows/[\w.-]+\.yml\) \|(.*)$',
      multiLine: true,
    ).allMatches(section))
      m.group(1)!: m.group(2)!,
  };

  test('CLAUDE.md has the "Which checks a PR gets" section', () {
    expect(start, isNot(-1), reason: 'the heading was renamed or removed');
    expect(rows, isNotEmpty, reason: 'the section has no workflow rows');
  });

  test("each row names checks its workflow's jobs post", () {
    final wrong = <String>[
      for (final MapEntry(key: name, value: row) in rows.entries)
        if (workflows[name] case final workflow?)
          for (final cellName in _cellNames(row.split(' | ').first))
            if (!_checkNames(workflow).any((c) => _names(cellName, c)))
              '$name: "$cellName" (jobs post: ${_checkNames(workflow)})',
    ];
    expect(wrong, isEmpty, reason: wrong.join('\n'));
  });

  group('the trigger parser', () {
    YamlMap parse(String source) => loadYaml(source) as YamlMap;

    test('reads every form of on:', () {
      expect(_runsOnPullRequests(parse('on: pull_request\njobs: {}')), isTrue);
      expect(
        _runsOnPullRequests(parse('on: [push, pull_request]\njobs: {}')),
        isTrue,
      );
      expect(
        _runsOnPullRequests(parse('on:\n  pull_request:\njobs: {}')),
        isTrue,
      );
      expect(_runsOnPullRequests(parse('on: [push]\njobs: {}')), isFalse);
    });

    test('expands a matrix check name', () {
      final names = _checkNames(
        parse(r'''
on: pull_request
jobs:
  a:
    name: run (${{ matrix.os }})
    strategy:
      matrix:
        os: [linux, mac]
'''),
      );
      expect(names, {'run (<os>)', 'run (linux)', 'run (mac)'});
    });
  });

  test('the trigger parser sees the workflows it should', () {
    // Guards the parsing: coverage.yml mentions pull_request only in
    // comments, and ci.yml runs on every PR.
    expect(prWorkflows, contains('ci.yml'));
    expect(prWorkflows, isNot(contains('coverage.yml')));
    expect(_pullRequestPaths(workflows['ci.yml']!), isEmpty);
  });

  test(
    'criterion 3: the table has one row per PR-triggered workflow',
    () {
      expect(rows.keys.toSet(), prWorkflows);
    },
  );

  test(
    'criteria 1-2: each filtered row names every trigger path',
    () {
      final missing = <String>[
        for (final name in prWorkflows)
          for (final path in _pullRequestPaths(workflows[name]!))
            if (!(rows[name] ?? '').contains('`$path`')) '$name: $path',
      ];
      expect(missing, isEmpty, reason: 'CLAUDE.md rows omit: $missing');
    },
  );

  test(
    'the Strip row counts the strip-smoke variants',
    skip: workflows.containsKey('strip-smoke.yml')
        ? null
        : 'no strip-smoke.yml: the sample strip has removed itself',
    () {
      final job =
          (workflows['strip-smoke.yml']!['jobs'] as YamlMap).values.first
              as YamlMap;
      final matrix = (job['strategy'] as YamlMap)['matrix'] as YamlMap;
      final variants = (matrix['include'] as YamlList).length;
      expect(rows['strip-smoke.yml'], contains('(x$variants)'));
    },
  );
}
