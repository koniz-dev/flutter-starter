// A sample strip must take the sample's localization keys with it, and only
// those.
//
// strip_sample_features.dart used to leave every ARB file alone, so a
// stripped tree kept the sample's keys, their `@key` metadata and their
// generated getters - dozens of strings nothing reads, all still waiting
// to be translated. Removing them has the opposite risk: a key that a kept
// file still reads, through whatever local it holds the localizations in,
// must stay, or the stripped tree no longer compiles.
//
// Each case strips a copy of the committed tree, never the repository.
@Timeout(Duration(minutes: 8))
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'strip_fixture_overlay.dart';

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
/// [prepare] edits the copy before its baseline commit.
Directory _copyOfHead({void Function(Directory root)? prepare}) {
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
  overlayCurrentStripInputs(
    root,
    currentPackage: currentPackage,
    fixturePackage: fixturePackage,
  );
  prepare?.call(root);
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

ProcessResult _strip(Directory root, List<String> flags) {
  final result = Process.runSync('dart', [
    '--packages=$_packages',
    'tool/strip_sample_features.dart',
    '--apply',
    ...flags,
  ], workingDirectory: root.path);
  expect(
    result.exitCode,
    0,
    reason: 'exit ${result.exitCode}\n${result.stdout}${result.stderr}',
  );
  return result;
}

/// Each ARB file in [dir], by file name, decoded.
Map<String, Map<String, dynamic>> _arbs(
  Directory root, [
  String dir = 'lib/l10n',
]) => {
  for (final file in Directory(
    '${root.path}/$dir',
  ).listSync().whereType<File>())
    if (file.path.endsWith('.arb'))
      file.uri.pathSegments.last:
          jsonDecode(file.readAsStringSync()) as Map<String, dynamic>,
};

Set<String> _messageKeys(Map<String, dynamic> arb) =>
    arb.keys.where((k) => !k.startsWith('@')).toSet();

/// Every hand-written Dart source in [root], by relative path. The generated
/// localizations declare every key and are left out.
Map<String, String> _dartSources(Directory root) => {
  for (final top in ['lib', 'test', 'integration_test', 'examples', 'docs'])
    if (Directory('${root.path}/$top').existsSync())
      for (final file in Directory(
        '${root.path}/$top',
      ).listSync(recursive: true).whereType<File>())
        if (file.path.endsWith('.dart') &&
            !file.path.startsWith('${root.path}/lib/l10n/'))
          file.path.substring(root.path.length + 1): file.readAsStringSync(),
};

/// The [keys] named by a `.key` member access anywhere in [sources].
Set<String> _memberAccesses(Iterable<String> sources, Set<String> keys) {
  final names = keys.toList()..sort((a, b) => b.length.compareTo(a.length));
  final access = RegExp('\\.\\s*(${names.join('|')})\\b');
  return {
    for (final source in sources)
      for (final m in access.allMatches(source)) m.group(1)!,
  };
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

/// Every generated file declares exactly the [kept] keys of [removed] + kept.
void _expectGeneratedMatch(
  Directory root,
  Set<String> kept,
  Set<String> removed,
) {
  final generated = _generated(root);
  expect(generated, isNotEmpty);
  for (final file in generated) {
    final source = file.readAsStringSync();
    expect(
      removed.where((k) => _declares(source, k)),
      isEmpty,
      reason: '${file.path} not regenerated',
    );
    expect(
      kept.where((k) => !_declares(source, k)),
      isEmpty,
      reason: file.path,
    );
  }
}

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
    ['addTask', 'taskTitle', 'deleteTask', 'noTasks', 'taskDetails'],
    ['cancel', 'featureFlagsDebug', 'retry', 'signOut', 'loading'],
  ),
  _Variant(
    'feature flags',
    ['--remove-feature-flags'],
    ['featureFlagsDebug', 'featureFlagsEmpty', 'featureFlagsUpdatedAt'],
    ['cancel', 'addTask', 'taskTitle', 'retry', 'signOut', 'loading'],
  ),
  _Variant(
    'both samples',
    [],
    ['addTask', 'featureFlagsDebug', 'taskTitle', 'featureFlagsEmpty'],
    ['retry', 'signOut', 'loading', 'appTitle', 'failureUnknown'],
  ),
];

/// A kept file reading two tasks keys through locals the strip's narrow
/// reader does not recognise. Built from parts so this file, which the strip
/// also scans, never holds the accesses itself.
String _probe(String package) => [
  "import 'package:flutter/widgets.dart';\n",
  "import 'package:$package/l10n/app_localizations.dart';\n\n",
  '/// Reads two tasks strings.\n',
  'List<String> probe(BuildContext context) {\n',
  '  final t = AppLocalizations.of(context)!;\n',
  "  final loc = lookupAppLocalizations(const Locale('en'));\n",
  '  return [t.',
  'addTask, loc.',
  'taskTitle];\n',
  '}\n',
].join();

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
      'and nothing a kept file uses',
      () {
        final root = current = _copyOfHead();
        final arbsBefore = _arbs(root);
        final sourcesBefore = _dartSources(root);

        _strip(root, variant.flags);

        final arbsAfter = _arbs(root);
        expect(arbsAfter.keys, unorderedEquals(arbsBefore.keys));
        final removed = _messageKeys(
          arbsBefore['app_en.arb']!,
        ).difference(_messageKeys(arbsAfter['app_en.arb']!));

        expect(removed, containsAll(variant.mustRemove));
        expect(removed.intersection(variant.mustKeep.toSet()), isEmpty);

        // Every ARB file loses the same keys, with their metadata.
        arbsBefore.forEach((name, before) {
          final after = arbsAfter[name]!;
          expect(
            _messageKeys(after),
            _messageKeys(before).difference(removed),
            reason: name,
          );
          for (final key in removed) {
            expect(after.containsKey('@$key'), isFalse, reason: '$name @$key');
          }
        });

        // Removed keys came from what the strip deleted or rewrote...
        final sourcesAfter = _dartSources(root);
        final goneOrRewritten = [
          for (final entry in sourcesBefore.entries)
            if (sourcesAfter[entry.key] != entry.value) entry.value,
        ];
        expect(
          removed.difference(_memberAccesses(goneOrRewritten, removed)),
          isEmpty,
          reason: 'removed keys nothing stripped had read',
        );
        // ...and nothing kept names them in any form.
        expect(_memberAccesses(sourcesAfter.values, removed), isEmpty);

        _expectGeneratedMatch(
          root,
          _messageKeys(arbsAfter['app_en.arb']!),
          removed,
        );
      },
      skip: skip,
    );
  }

  test(
    'a key a kept file reads through any local survives, and the tree '
    'still analyzes',
    () {
      const probe = 'lib/core/localization/adopter_probe.dart';
      final root = current = _copyOfHead(
        prepare: (root) =>
            File('${root.path}/$probe')
                .writeAsStringSync(_probe(_packageName(root))),
      );

      _strip(root, ['--remove-tasks']);

      final en = _messageKeys(_arbs(root)['app_en.arb']!);
      expect(en, containsAll(['addTask', 'taskTitle']));
      expect(en, isNot(contains('noTasks')), reason: 'the strip did run');
      _expectGeneratedMatch(root, en, {'noTasks'});

      // Reuse the resolved dependencies, but resolve the app itself against
      // the archived fixture. A working rename can have a different package
      // name from HEAD, whose namespace the fixture deliberately preserves.
      final config = jsonDecode(
        File(_packages).readAsStringSync(),
      ) as Map<String, dynamic>;
      final packages = (config['packages'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      final app = packages.singleWhere(
        (package) => package['name'] == _packageName(Directory.current),
      );
      app['name'] = _packageName(root);
      app['rootUri'] = '../';
      Directory('${root.path}/.dart_tool').createSync();
      File(
        '${root.path}/.dart_tool/package_config.json',
      ).writeAsStringSync(jsonEncode(config));
      final analyze = Process.runSync('flutter', [
        'analyze',
        '--no-pub',
        probe,
      ], workingDirectory: root.path);
      expect(
        analyze.exitCode,
        0,
        reason: '${analyze.stdout}${analyze.stderr}',
      );
    },
    skip: skip,
  );

  test('ARB files come from the arb-dir l10n.yaml names', () {
    final root = current = _copyOfHead(
      prepare: (root) {
        final custom = Directory('${root.path}/lib/i18n')..createSync();
        for (final arb in Directory(
          '${root.path}/lib/l10n',
        ).listSync().whereType<File>().where((f) => f.path.endsWith('.arb'))) {
          arb.renameSync('${custom.path}/${arb.uri.pathSegments.last}');
        }
        final config = File('${root.path}/l10n.yaml');
        config.writeAsStringSync(
          config.readAsStringSync().replaceFirst(
            RegExp(r'^arb-dir:.*$', multiLine: true),
            'arb-dir: lib/i18n\noutput-dir: lib/l10n',
          ),
        );
      },
    );

    _strip(root, ['--remove-feature-flags']);

    final en = _messageKeys(_arbs(root, 'lib/i18n')['app_en.arb']!);
    expect(en, isNot(contains('featureFlagsDebug')));
    expect(en, contains('addTask'));
    _expectGeneratedMatch(root, en, {'featureFlagsDebug'});
  }, skip: skip);

  test('an arb-dir with no ARB files removes nothing, and says so', () {
    final root = current = _copyOfHead(
      prepare: (root) {
        final config = File('${root.path}/l10n.yaml');
        config.writeAsStringSync(
          config.readAsStringSync().replaceFirst(
            RegExp(r'^arb-dir:.*$', multiLine: true),
            'arb-dir: lib/no_arb_files_here',
          ),
        );
      },
    );
    final before = _arbs(root);

    final result = _strip(root, ['--remove-feature-flags']);

    expect('${result.stdout}', contains('no localization keys were removed'));
    expect(_arbs(root), before);
  }, skip: skip);
}
