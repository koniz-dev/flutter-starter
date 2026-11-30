import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final skip = File('tool/strip_sample_features.dart').existsSync()
      ? null
      : 'sample strip has removed its own tooling';
  test(
    'removing tasks drops its native scenario and keeps session E2E',
    () {
      final fixture = Directory.systemTemp.createTempSync('strip_e2e_');
      addTearDown(() => fixture.deleteSync(recursive: true));
      final listed = Process.runSync('git', [
        'ls-files',
        '-z',
        '--cached',
        '--others',
        '--exclude-standard',
      ]);
      expect(listed.exitCode, 0, reason: '${listed.stderr}');
      for (final relative
          in (listed.stdout as String).split('\u0000').toSet()) {
        if (relative.isEmpty) continue;
        final source = File(relative);
        if (!source.existsSync()) continue;
        final target = File('${fixture.path}/$relative');
        target.parent.createSync(recursive: true);
        source.copySync(target.path);
      }
      final config = File('.dart_tool/package_config.json').absolute;
      final targetConfig = File(
        '${fixture.path}/.dart_tool/package_config.json',
      );
      targetConfig.parent.createSync(recursive: true);
      config.copySync(targetConfig.path);

      final stripped = Process.runSync(
        'dart',
        [
          '--packages=${config.path}',
          '${fixture.path}/tool/strip_sample_features.dart',
          '--apply',
          '--remove-tasks',
          '--force',
        ],
        workingDirectory: fixture.path,
      );
      expect(
        stripped.exitCode,
        0,
        reason: '${stripped.stdout}\n${stripped.stderr}',
      );
      expect(
        File('${fixture.path}/integration_test/tasks_scenario.dart')
            .existsSync(),
        isFalse,
      );
      expect(
        File('${fixture.path}/integration_test/helpers/app_harness.dart')
            .existsSync(),
        isTrue,
      );
      final target = File(
        '${fixture.path}/integration_test/app_e2e_test.dart',
      ).readAsStringSync();
      expect(target, isNot(contains('registerTasksScenario')));
      expect(target, contains('restored session and persisted logout'));
    },
    skip: skip,
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
