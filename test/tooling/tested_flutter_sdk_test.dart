import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

void main() {
  final tested = File('.github/flutter-version').readAsStringSync().trim();
  final setup = loadYaml(
    File('.github/actions/setup-flutter/action.yml').readAsStringSync(),
  ) as YamlMap;

  test(
    'the tested SDK is exact and all primary installers share its source',
    () {
      expect(tested, matches(RegExp(r'^\d+\.\d+\.\d+$')));
      final steps = (setup['runs'] as YamlMap)['steps'] as YamlList;
      final read = steps.cast<YamlMap>().singleWhere(
        (s) => s['id'] == 'version',
      );
      expect('${read['run']}', contains('check_flutter_version.sh" --print'));
      final install = steps.cast<YamlMap>().singleWhere(
        (s) => '${s['uses']}'.startsWith('subosito/flutter-action@'),
      );
      expect(
        (install['with'] as YamlMap)['flutter-version'],
        r'${{ steps.version.outputs.version }}',
      );
      expect(
        steps.cast<YamlMap>().last['run'],
        contains('check_flutter_version.sh"'),
      );

      var primarySetups = 0;
      for (final file in Directory(
        '.github/workflows',
      ).listSync().whereType<File>()) {
        final workflow = loadYaml(file.readAsStringSync()) as YamlMap;
        for (final job
            in (workflow['jobs'] as YamlMap).values.cast<YamlMap>()) {
          if (job['steps'] is! YamlList) continue;
          for (final step in (job['steps'] as YamlList).cast<YamlMap>()) {
            final uses = '${step['uses']}';
            if (step['name'] == 'Setup Flutter') {
              expect(
                uses,
                './.github/actions/setup-flutter',
                reason: file.path,
              );
            }
            if (uses == './.github/actions/setup-flutter') primarySetups++;
            if (uses.startsWith('subosito/flutter-action@')) {
              expect(
                file.uri.pathSegments.last,
                'latest-stable.yml',
                reason: '${file.path} bypasses the tested SDK source',
              );
            }
          }
        }
      }
      expect(primarySetups, isPositive);
    },
  );

  test(
    'latest stable is an independent scheduled/manual compatibility gate',
    () {
      final workflow = loadYaml(
        File('.github/workflows/latest-stable.yml').readAsStringSync(),
      ) as YamlMap;
      final triggers = workflow['on'] as YamlMap;
      expect(triggers.keys.toSet(), {'schedule', 'workflow_dispatch'});
      expect(triggers['schedule'] as YamlList, hasLength(1));
      final job = (workflow['jobs'] as YamlMap)['compatibility'] as YamlMap;
      expect(job['name'], isNot('Quality gate'));
      expect(
        job['if'],
        "github.event_name == 'workflow_dispatch' || "
        'github.event.repository.is_template',
      );
      expect(job['continue-on-error'], isNull);
      final steps = (job['steps'] as YamlList).cast<YamlMap>();
      final install = steps.singleWhere(
        (s) => '${s['uses']}'.startsWith('subosito/flutter-action@'),
      );
      expect((install['with'] as YamlMap)['channel'], 'stable');
      expect((install['with'] as YamlMap)['flutter-version'], isNull);
      final host = steps.singleWhere(
        (s) => s['name'] == 'Full host compatibility gate',
      );
      expect(host['run'], contains('./scripts/dev/audit_template.sh --ci'));
      expect(host['run'], contains('set -o pipefail'));
      expect(host['continue-on-error'], isNull);
      final android = steps.singleWhere(
        (s) => s['name'] == 'Android toolchain compatibility',
      );
      expect('${android['run']}', contains('flutter build apk --debug'));
      final primary = loadYaml(
        File('.github/workflows/ci.yml').readAsStringSync(),
      ) as YamlMap;
      expect((primary['on'] as YamlMap).containsKey('pull_request'), isTrue);
      expect(
        ((primary['jobs'] as YamlMap)['quality'] as YamlMap)['name'],
        'Quality gate',
      );
    },
  );

  group(
    'local SDK setup check',
    () {
      late Directory fixture;
      late File version;
      late File marker;

      setUp(() {
        fixture = Directory.systemTemp.createTempSync('tested flutter ');
        final script = File(
          '${fixture.path}/scripts/dev/check_flutter_version.sh',
        );
        script.parent.createSync(recursive: true);
        File('scripts/dev/check_flutter_version.sh').copySync(script.path);
        version = File('${fixture.path}/.github/flutter-version');
        version.parent.createSync(recursive: true);
        version.writeAsStringSync('$tested\n');
        marker = File('${fixture.path}/called');
        final flutter = File('${fixture.path}/bin/flutter');
        flutter.parent.createSync();
        flutter.writeAsStringSync(
          '''
#!/usr/bin/env bash
printf called > "\$SDK_CHECK_MARKER"
printf 'Flutter %s • channel stable\n' "\$SDK_CHECK_VERSION"
'''
              .trimLeft(),
        );
        Process.runSync('chmod', ['+x', flutter.path]);
      });

      tearDown(() => fixture.deleteSync(recursive: true));

      ProcessResult run(List<String> args, {String? active}) => Process.runSync(
        'bash',
        ['${fixture.path}/scripts/dev/check_flutter_version.sh', ...args],
        // The source is relative to the script, not the caller's cwd.
        workingDirectory: Directory.systemTemp.path,
        environment: {
          'PATH': '${fixture.path}/bin:${Platform.environment['PATH']}',
          'SDK_CHECK_MARKER': marker.path,
          'SDK_CHECK_VERSION': active ?? tested,
        },
      );

      test('printing the source does not invoke or require Flutter', () {
        final result = run(['--print']);
        expect(result.exitCode, 0);
        expect('${result.stdout}'.trim(), tested);
        expect(marker.existsSync(), isFalse);
      });

      test(
        'the composite exports the actual source from paths with spaces',
        () {
          version.writeAsStringSync('3.99.7\r\n');
          final output = File('${fixture.path}/github output');
          final steps = (setup['runs'] as YamlMap)['steps'] as YamlList;
          final read = steps.cast<YamlMap>().singleWhere(
            (step) => step['id'] == 'version',
          );
          final result = Process.runSync(
            'bash',
            ['-c', '${read['run']}'],
            workingDirectory: Directory.systemTemp.path,
            environment: {
              'GITHUB_WORKSPACE': fixture.path,
              'GITHUB_OUTPUT': output.path,
            },
          );
          expect(result.exitCode, 0, reason: '${result.stderr}');
          expect(output.readAsStringSync(), 'version=3.99.7\n');
          expect(marker.existsSync(), isFalse);
        },
      );

      test('the active tested SDK is accepted', () {
        final result = run([]);
        expect(result.exitCode, 0, reason: '${result.stderr}');
        expect(marker.existsSync(), isTrue);
      });

      test('a different SDK fails without modifying project files', () {
        final result = run([], active: '3.47.0');
        expect(result.exitCode, 1);
        expect('${result.stderr}', contains('Expected Flutter $tested'));
        expect(version.readAsStringSync(), '$tested\n');
      });

      test('the version source accepts CRLF checkouts', () {
        version.writeAsStringSync('$tested\r\n');
        expect(run(['--print']).exitCode, 0);
      });

      for (final invalid in ['stable', '3.50', '3.50.1\n3.50.2']) {
        test(
          'a non-exact version is rejected: ${invalid.replaceAll('\n', '/')}',
          () {
            version.writeAsStringSync(invalid);
            expect(run(['--print']).exitCode, 1);
            expect(marker.existsSync(), isFalse);
          },
        );
      }

      test('a missing source and unknown arguments fail', () {
        expect(run(['--invalid']).exitCode, 2);
        version.deleteSync();
        expect(run(['--print']).exitCode, 1);
      });
    },
    skip: Platform.isWindows
        ? 'Shell fixture uses POSIX PATH and chmod'
        : false,
  );
}
