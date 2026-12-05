import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _block(String script, String opening, String closing) {
  final start = script.indexOf('$opening\n');
  expect(start, isNot(-1), reason: 'Missing generator block: $opening');
  final body = start + opening.length + 1;
  return script.substring(body, script.indexOf('\n$closing\n', body) + 1);
}

String _shellBlock(String path) => _block(
  File('scripts/dev/create_feature.sh').readAsStringSync(),
  'cat > "$path" <<EOF',
  'EOF',
);

void main() {
  const templates = {
    r'$BASE_DIR/presentation/providers/${FEATURE_NAME}_provider.dart':
        'lib/features/{{feature_name}}/presentation/providers/'
        '{{feature_name}}_provider.dart',
    r'$TEST_DIR/${FEATURE_NAME}_provider_test.dart':
        'test/features/{{feature_name}}/'
        '{{#include_tests}}{{feature_name}}_provider_test.dart'
        '{{/include_tests}}',
  };
  for (final entry in templates.entries) {
    test('provider generation parity: ${entry.key}', () {
      final shell = _shellBlock(entry.key);
      final psPath = entry.key
          .replaceAll(r'$BASE_DIR', r'lib/features/$($FeatureName)')
          .replaceAll(r'$TEST_DIR', r'test/features/$($FeatureName)')
          .replaceAll(r'${FEATURE_NAME}', r'$($FeatureName)');
      final powershell = _block(
        File('scripts/dev/create_feature.ps1')
            .readAsStringSync()
            .replaceAll('\r\n', '\n'),
        'Write-GeneratedFile "$psPath" @"',
        '"@',
      );
      expect(
        powershell,
        shell
            .replaceAll(r'${FEATURE_NAME}', r'${FeatureName}')
            .replaceAll(r'${FEATURE_PASCAL}', r'${FeaturePascal}')
            .replaceAll(r'${FEATURE_CAMEL}', r'${FeatureCamel}')
            .replaceAll(r'\`', '``'),
      );
      final brick = File('bricks/feature_clean/__brick__/${entry.value}');
      if (brick.existsSync()) {
        expect(
          brick
              .readAsStringSync()
              .replaceAll('{{feature_name}}', r'${FEATURE_NAME}')
              .replaceAll('{{class_name}}', r'${FEATURE_PASCAL}')
              .replaceAll('{{class_name.camelCase()}}', r'${FEATURE_CAMEL}')
              .replaceAll('`', r'\`'),
          shell,
        );
      }
    });
  }

  test(
    'generated provider passes its session and overlapping-load tests',
    () async {
      final fixture = Directory.systemTemp.createTempSync('scaffold-load-');
      addTearDown(() => fixture.deleteSync(recursive: true));
      final script = File('scripts/dev/create_feature.sh').readAsStringSync();
      // Render the actual emitted files without mutating the adopter's tree.
      // Only this temporary feature's imports move; core uses the real project.
      final blocks = RegExp(
        r'cat > "([^"\n]+)" <<EOF\n([\s\S]*?)\nEOF\n',
      ).allMatches(script);
      const feature = 'load_probe';
      final ownPrefix = RegExp('package:[a-zA-Z0-9_]+/features/load_probe/');
      final featureUri = fixture.uri
          .resolve('lib/features/$feature/')
          .toString();
      String render(String text) => text
          .replaceAll(r'$BASE_DIR', 'lib/features/$feature')
          .replaceAll(r'$TEST_DIR', 'test/features/$feature')
          .replaceAll(r'${FEATURE_NAME}', feature)
          .replaceAll(r'${FEATURE_PASCAL}', 'LoadProbe')
          .replaceAll(r'${FEATURE_CAMEL}', 'loadProbe')
          .replaceAll(r'${FEATURE_PARAM}', 'load-probe')
          .replaceAll(r'\$', r'$')
          .replaceAll(r'\`', '`')
          .replaceAll(ownPrefix, featureUri);
      for (final block in blocks) {
        final file = File('${fixture.path}/${render(block[1]!)}');
        file.parent.createSync(recursive: true);
        file.writeAsStringSync(render(block[2]!));
      }
      final target =
          '${fixture.path}/test/features/$feature/'
          '${feature}_provider_test.dart';
      expect(File(target).existsSync(), isTrue);
      final result = await Process.run('flutter', [
        'test',
        '--no-pub',
        '--reporter=expanded',
        target,
      ]);
      expect(
        result.exitCode,
        0,
        reason: '${result.stdout}\n${result.stderr}',
      );
      expect(result.stdout.toString(), contains('All tests passed!'));
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
