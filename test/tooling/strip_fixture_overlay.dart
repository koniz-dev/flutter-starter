import 'dart:io';

/// Overlays a working strip tool and its matching inputs onto an archived app.
///
/// A tool's golden manifest can change before HEAD contains the new files.
/// Keep that manifest and its golden/native harness inputs from the same tree,
/// while preserving the archived app's package name for rename fixtures.
void overlayCurrentStripInputs(
  Directory fixture, {
  required String currentPackage,
  required String fixturePackage,
}) {
  final inputs = <File>[
    File('tool/strip_sample_features.dart'),
    for (final path in ['tool/golden', 'integration_test'])
      if (Directory(path).existsSync())
        ...Directory(path)
            .listSync(recursive: true, followLinks: false)
            .whereType<File>()
            .where((file) => file.path.endsWith('.dart')),
  ];
  for (final input in inputs) {
    final target = File('${fixture.path}/${input.path}');
    target.parent.createSync(recursive: true);
    target.writeAsStringSync(
      input.readAsStringSync().replaceAll(
        'package:$currentPackage/',
        'package:$fixturePackage/',
      ),
    );
  }
}
