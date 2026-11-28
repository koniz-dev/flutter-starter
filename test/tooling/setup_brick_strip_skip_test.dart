// Every sample strip deletes tool/strip_sample_features.dart but keeps the
// setup brick unless --remove-bricks was given. Running the brick again and
// answering "no" to a sample then threw from post_gen, because the strip it
// started could not find the tool. This runs the hook's runSampleStrip on a
// scratch directory without the tool.
//
// As in setup_brick_placeholder_test.dart, the hook runs in a `dart`
// subprocess so that deleting bricks/ does not break analysis, and the file
// skips when there is no brick.
@Timeout(Duration(minutes: 3))
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _brick = 'bricks/flutter_starter_setup';

void main() {
  final skip = File('$_brick/hooks/post_gen.dart').existsSync()
      ? null
      : 'bricks/ has been removed';

  for (final (label, tasksOnly, featureFlagsOnly) in [
    ('both samples', false, false),
    ('tasks only', true, false),
    ('feature flags only', false, true),
  ]) {
    test('a strip of $label in a tree without the strip tool is skipped '
        'with a notice', () async {
      final root = Directory.systemTemp.createTempSync('setup_brick_strip_');
      final scripts = Directory.systemTemp.createTempSync('strip_hook_');
      addTearDown(() {
        root.deleteSync(recursive: true);
        scripts.deleteSync(recursive: true);
      });
      final hook = File('$_brick/hooks/post_gen.dart').absolute.uri;
      final script = File('${scripts.path}/run_hook.dart')
        ..writeAsStringSync(
          "import 'package:mason/mason.dart';\n"
          "import '$hook' as hook;\n"
          'Future<void> main(List<String> args) => hook.runSampleStrip(\n'
          '  args[0],\n'
          '  Logger(),\n'
          '  tasksOnly: $tasksOnly,\n'
          '  featureFlagsOnly: $featureFlagsOnly,\n'
          ');\n',
        );
      final packages = File('.dart_tool/package_config.json').absolute.path;

      final result = await Process.run('dart', [
        '--packages=$packages',
        script.path,
        root.path,
      ]);
      final output = '${result.stdout}${result.stderr}';

      expect(result.exitCode, 0, reason: output);
      expect(output, contains('tool/strip_sample_features.dart is not in'));
      expect(output, isNot(contains('Could not find file')));
      expect(output, isNot(contains('Running strip_sample_features')));
      expect(root.listSync(), isEmpty, reason: 'nothing was written');
    }, skip: skip);
  }
}
