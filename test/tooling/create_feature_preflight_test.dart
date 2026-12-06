@TestOn('mac-os || linux')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final tree in ['lib', 'test']) {
    test(
      'dangling $tree feature link is refused before any generation',
      () async {
        final root = Directory.systemTemp.createTempSync('feature_preflight_');
        addTearDown(() => root.deleteSync(recursive: true));
        final script = File('${root.path}/scripts/dev/create_feature.sh');
        script.parent.createSync(recursive: true);
        script.writeAsStringSync(
          File('scripts/dev/create_feature.sh').readAsStringSync(),
        );
        final link = Link('${root.path}/$tree/features/probe');
        link.parent.createSync(recursive: true);
        final target = '${root.path}/missing_feature';
        link.createSync(target);
        final other = tree == 'lib' ? 'test' : 'lib';

        final result = await Process.run('/bin/bash', [script.path, 'probe']);

        expect(result.exitCode, isNot(0));
        expect(
          FileSystemEntity.typeSync(link.path, followLinks: false),
          FileSystemEntityType.link,
        );
        expect(link.targetSync(), target);
        expect(
          Directory('${root.path}/$other/features/probe').existsSync(),
          isFalse,
          reason: 'preflight must leave the opposite feature tree absent',
        );
        expect(result.stderr, contains('refusing to overwrite'));
        expect(result.stdout, isNot(contains('Creating feature:')));
      },
    );
  }
}
