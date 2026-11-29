// Scratch evidence test (not on main): the box 2 sizes and text scales with
// the real Roboto font loaded from the Flutter SDK's material_fonts, instead
// of the Ahem test font. Copied into test/ for the run, then removed.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_starter/shared/widgets/error_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _fonts = '/usr/local/share/flutter/bin/cache/artifacts/material_fonts';
// Long enough to overflow before the fix with a real font, as the audit
// reported (the Ahem test font overflows with a shorter one).
const _message =
    'Could not load the items because the server did not respond in time. '
    'Check your connection, then try again.';

Future<void> _load(String family, String file) async {
  final bytes = File('$_fonts/$file').readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  await loader.load();
}

void main() {
  setUpAll(() async {
    await _load('Roboto', 'Roboto-Regular.ttf');
    await _load('MaterialIcons', 'MaterialIcons-Regular.otf');
  });

  for (final size in const [Size(568, 320), Size(640, 360)]) {
    for (final scale in const [1.0, 2.0]) {
      testWidgets('Roboto ${size.width.toInt()}x${size.height.toInt()} '
          'at ${scale}x: no overflow, retry reachable', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        var retried = 0;
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(fontFamily: 'Roboto'),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: Scaffold(
              body: AppErrorWidget(message: _message, onRetry: () => retried++),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        final retry = find.text('Retry');
        await tester.ensureVisible(retry);
        await tester.pumpAndSettle();
        final rect = tester.getRect(retry);
        // ignore: avoid_print
        print('retry rect after scroll: $rect (viewport ${size.height})');
        expect(rect.bottom, lessThanOrEqualTo(size.height));
        await tester.tap(retry);
        expect(retried, 1);
      });
    }
  }
}
