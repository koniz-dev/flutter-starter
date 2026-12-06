import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

void main() {
  test('post-strip smoke executes localized display-name verification', () {
    final file = File('.github/workflows/scripts-smoke.yml');
    if (!file.existsSync()) {
      markTestSkipped('scripts-smoke.yml is not in this tree');
      return;
    }
    final jobs =
        (loadYaml(file.readAsStringSync()) as YamlMap)['jobs'] as YamlMap;
    final steps = (jobs['setup-brick'] as YamlMap)['steps'] as YamlList;
    final step = steps.cast<YamlMap>().singleWhere(
      (step) =>
          step['name'] == 'Stripping after the rename keeps the display name',
    );
    final run = step['run'] as String;
    const titleCheck =
        "flutter test test/main_test.dart --plain-name 'localized app title'";
    expect(run, contains(titleCheck));
    expect(
      run.indexOf(titleCheck),
      greaterThan(run.indexOf('flutter pub get')),
    );
    expect(
      run.indexOf(titleCheck),
      greaterThan(run.indexOf('flutter analyze')),
    );
    expect(
      run.indexOf('flutter test --timeout=5m'),
      greaterThan(run.indexOf(titleCheck)),
    );
    expect(run, isNot(contains('grep -n "title:')));
  });
}
