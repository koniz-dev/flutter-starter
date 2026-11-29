// A sample strip must take the sample's localization keys with it.
//
// strip_sample_features.dart used to leave every ARB file alone, so a
// stripped tree kept the sample's keys, their `@key` metadata and their
// generated getters - dozens of strings nothing reads, all still waiting
// to be translated. The rule: a key some file read before the strip and
// nothing reads after it was the removed sample's, and goes from every ARB
// file and from the generated localizations. A key nothing read before is
// the project's own and stays.
//
// Each variant strips a copy of the committed tree, never the repository.
@Timeout(Duration(minutes: 5))
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

final String _packages = File(
  '.dart_tool/package_config.json',
).absolute.path;

String _packageName(Directory root) {
  final pubspec = File('${root.path}/pubspec.yaml').readAsStringSync();
  return RegExp(
    r'^name:\s*(\S+)\s*$',
    multiLine: true,
  ).firstMatch(pubspec)!.group(1)!;
}

/// A git repository holding HEAD's tracked files and the current strip tool.
Directory _copyOfHead() {
  final root = Directory.systemTemp.createTempSync('strip_arb_');
  final archive = '${root.path}.tar';
  void check(ProcessResult result, String what) {
    if (result.exitCode == 0) return;
    root.deleteSync(recursive: true);
    final tar = File(archive);
    if (tar.existsSync()) tar.deleteSync();
    fail(
      '$what exited ${result.exitCode}\n'
      'stdout: ${result.stdout}\nstderr: ${result.stderr}',
    );
  }

  check(
    Process.runSync('git', ['archive', '-o', archive, 'HEAD']),
    'git archive -o $archive HEAD',
  );
  check(
    Process.runSync('tar', ['-xf', archive, '-C', root.path]),
    'tar -xf $archive',
  );
  File(archive).deleteSync();
  final currentPackage = _packageName(Directory.current);
  final fixturePackage = _packageName(root);
  File('${root.path}/tool/strip_sample_features.dart').writeAsStringSync(
    File('tool/strip_sample_features.dart').readAsStringSync().replaceAll(
      'package:$currentPackage/',
      'package:$fixturePackage/',
    ),
  );
  for (final args in [
    ['init', '-q'],
    ['add', '--all'],
    [
      '-c',
      'core.hooksPath=/dev/null',
      '-c',
      'user.name=Fixture',
      '-c',
      'user.email=fixture@example.invalid',
      'commit',
      '-qm',
      'baseline',
    ],
  ]) {
    check(
      Process.runSync('git', args, workingDirectory: root.path),
      'git ${args.join(' ')}',
    );
  }
  return root;
}

/// Each ARB file under lib/l10n, by file name, decoded.
Map<String, Map<String, dynamic>> _arbs(Directory root) => {
  for (final file in Directory(
    '${root.path}/lib/l10n',
  ).listSync().whereType<File>())
    if (file.path.endsWith('.arb'))
      file.uri.pathSegments.last:
          jsonDecode(file.readAsStringSync()) as Map<String, dynamic>,
};

Set<String> _messageKeys(Map<String, dynamic> arb) =>
    arb.keys.where((k) => !k.startsWith('@')).toSet();

/// Keys read from an AppLocalizations anywhere the analyzer looks: through an
/// identifier ending in l10n, a local named after a locale, or an
/// `AppLocalizations.of(...)` / `lookupAppLocalizations(...)` call. Generic
/// keys (`add`, `delete`) are list and repository methods too, so a bare
/// member access is not a read.
Set<String> _keysRead(Directory root, Set<String> keys) {
  final locales = {
    for (final arb in _arbs(root).values) arb['@@locale'] as String,
  };
  final names = keys.toList()..sort((a, b) => b.length.compareTo(a.length));
  final read = RegExp(
    '(?:'
    r'\b\w*[lL]10n'
    '|\\b(?:${locales.join('|')})'
    r'|(?:AppLocalizations\w*(?:\.of)?|lookupAppLocalizations)'
    r'\((?:[^()]|\([^()]*\))*\)!?'
    ')'
    r'\s*\??\.\s*'
    '(${names.join('|')})'
    r'\b',
  );
  final found = <String>{};
  for (final top in ['lib', 'test', 'integration_test', 'examples', 'docs']) {
    final dir = Directory('${root.path}/$top');
    if (!dir.existsSync()) continue;
    for (final file in dir.listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart') ||
          file.path.startsWith('${root.path}/lib/l10n/')) {
        continue;
      }
      found.addAll(
        read.allMatches(file.readAsStringSync()).map((m) => m.group(1)!),
      );
    }
  }
  return found;
}

/// The generated sources: the base class and one subclass per locale.
List<File> _generated(Directory root) => [
  for (final file in Directory(
    '${root.path}/lib/l10n',
  ).listSync().whereType<File>())
    if (RegExp(r'app_localizations(_\w+)?\.dart$').hasMatch(file.path)) file,
];

bool _declares(String source, String key) =>
    RegExp('\\bString\\s+(?:get\\s+)?$key\\b').hasMatch(source);

class _Variant {
  const _Variant(this.name, this.flags, this.mustRemove, this.mustKeep);

  final String name;
  final List<String> flags;

  /// Hand-checked: read only by the removed sample's screens.
  final List<String> mustRemove;

  /// Hand-checked: read by something kept, or by nothing even before the
  /// strip (`loading`), which makes it the project's, not a sample's.
  final List<String> mustKeep;
}

const _variants = [
  _Variant(
    'tasks',
    ['--remove-tasks'],
    ['addTask', 'taskTitle', 'save', 'delete', 'tasks', 'updatedAt'],
    ['cancel', 'featureFlagsDebug', 'retry', 'signOut', 'loading'],
  ),
  _Variant(
    'feature flags',
    ['--remove-feature-flags'],
    ['featureFlagsDebug', 'featureFlagsEmpty', 'featureFlagsUpdatedAt'],
    ['cancel', 'addTask', 'save', 'retry', 'signOut', 'loading'],
  ),
  _Variant(
    'both samples',
    [],
    ['addTask', 'featureFlagsDebug', 'cancel', 'save', 'refresh'],
    ['retry', 'signOut', 'loading', 'appTitle', 'failureUnknown'],
  ),
];

void main() {
  final skip = File('tool/strip_sample_features.dart').existsSync()
      ? null
      : 'the strip tool has been removed';

  Directory? current;
  tearDown(() {
    final dir = current;
    current = null;
    if (dir != null && dir.existsSync()) dir.deleteSync(recursive: true);
  });

  for (final variant in _variants) {
    test(
      'stripping ${variant.name} removes its ARB keys and their getters, '
      'and keeps every key still read',
      () {
        final root = current = _copyOfHead();
        final arbsBefore = _arbs(root);
        final allKeys = {
          for (final arb in arbsBefore.values) ..._messageKeys(arb),
        };
        final readBefore = _keysRead(root, allKeys);

        final result = Process.runSync('dart', [
          '--packages=$_packages',
          'tool/strip_sample_features.dart',
          '--apply',
          ...variant.flags,
        ], workingDirectory: root.path);
        expect(
          result.exitCode,
          0,
          reason: 'exit ${result.exitCode}\n${result.stdout}${result.stderr}',
        );

        final readAfter = _keysRead(root, allKeys);
        final removed = readBefore.difference(readAfter);
        expect(removed, containsAll(variant.mustRemove));
        expect(removed.intersection(variant.mustKeep.toSet()), isEmpty);

        final arbsAfter = _arbs(root);
        expect(arbsAfter.keys, unorderedEquals(arbsBefore.keys));
        arbsBefore.forEach((name, before) {
          final after = arbsAfter[name]!;
          expect(
            _messageKeys(after),
            _messageKeys(before).difference(removed),
            reason: '$name keeps exactly the keys the strip did not orphan',
          );
          for (final key in removed) {
            expect(after.containsKey('@$key'), isFalse, reason: '$name @$key');
          }
          expect(readAfter.difference(_messageKeys(after)), isEmpty);
        });

        final generated = _generated(root);
        expect(generated, hasLength(arbsBefore.length + 1));
        for (final file in generated) {
          final source = file.readAsStringSync();
          final survivors = removed.where((k) => _declares(source, k));
          expect(survivors, isEmpty, reason: '${file.path} not regenerated');
          final kept = _messageKeys(arbsAfter.values.first);
          final missing = kept.where((k) => !_declares(source, k));
          expect(missing, isEmpty, reason: file.path);
        }
      },
      skip: skip,
    );
  }
}
