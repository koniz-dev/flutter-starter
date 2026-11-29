// AppErrorWidget laid its icon, message and retry button out in a Column
// that could not scroll, so a phone in landscape at twice the text size
// overflowed and pushed the retry button off-screen.

import 'package:flutter_starter/shared/widgets/error_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _message =
    'Could not load the items. Check your connection and try again.';

void main() {
  const sizes = [Size(568, 320), Size(640, 360)];
  const scales = [1.0, 2.0];

  for (final size in sizes) {
    for (final scale in scales) {
      testWidgets(
        '${size.width.toInt()}x${size.height.toInt()} at ${scale}x text: '
        'no overflow, retry reachable',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);

          var retried = 0;
          await tester.pumpWidget(
            MaterialApp(
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: Scaffold(
                body: AppErrorWidget(
                  message: _message,
                  onRetry: () => retried++,
                ),
              ),
            ),
          );

          expect(tester.takeException(), isNull);

          final retry = find.text('Retry');
          await tester.ensureVisible(retry);
          await tester.pumpAndSettle();

          final rect = tester.getRect(retry);
          expect(rect.top, greaterThanOrEqualTo(0));
          expect(rect.bottom, lessThanOrEqualTo(size.height));

          await tester.tap(retry);
          expect(retried, 1);
        },
      );
    }
  }

  testWidgets('centres its content when it fits', (tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: AppErrorWidget(message: 'Error')),
      ),
    );

    final icon = tester.getCenter(find.byIcon(Icons.error_outline));
    final text = tester.getCenter(find.text('Error'));
    expect(icon.dx, closeTo(400, 0.5));
    // Icon and message are a centred group: they straddle the middle.
    expect(icon.dy, lessThan(600));
    expect(text.dy, greaterThan(600));
  });

  testWidgets('lays out inside a parent with unbounded height', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [AppErrorWidget(message: 'Error', onRetry: () {})],
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Retry'), findsOneWidget);
  });

  // Dialogs and intrinsic-size parents ask their children for intrinsic
  // dimensions, which a LayoutBuilder cannot answer.
  for (final (name, wrap) in <(String, Widget Function(Widget))>[
    ('AlertDialog content', (child) => AlertDialog(content: child)),
    ('IntrinsicHeight', (child) => IntrinsicHeight(child: child)),
    ('IntrinsicWidth', (child) => IntrinsicWidth(child: child)),
    (
      'SliverFillRemaining(hasScrollBody: false)',
      (child) => CustomScrollView(
        slivers: [SliverFillRemaining(hasScrollBody: false, child: child)],
      ),
    ),
  ]) {
    testWidgets('lays out as $name', (tester) async {
      var retried = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: wrap(
              AppErrorWidget(message: _message, onRetry: () => retried++),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Retry'));
      expect(retried, 1);
    });
  }
}
