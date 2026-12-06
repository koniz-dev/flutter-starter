import 'package:flutter/rendering.dart';
import 'package:flutter_starter/shared/accessibility/accessibility_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const Key _viewport = ValueKey('viewport');
const Key _source = ValueKey('source');

Widget _image({BoxFit? fit, bool decorative = false}) => MaterialApp(
  home: Scaffold(
    body: Center(
      child: SizedBox(
        key: _viewport,
        width: 100,
        height: 50,
        child: AccessibleImage(
          width: 100,
          height: 50,
          fit: fit,
          semanticLabel: 'Accessible photo',
          isDecorative: decorative,
          image: Semantics(
            image: true,
            label: 'Inner image',
            child: const SizedBox(
              key: _source,
              width: 100,
              height: 100,
              child: ColoredBox(color: Colors.red),
            ),
          ),
        ),
      ),
    ),
  ),
);

List<SemanticsData> _images(WidgetTester tester) {
  final images = <SemanticsData>[];
  bool visit(SemanticsNode node) {
    final data = node.getSemanticsData();
    if (data.flagsCollection.isImage) images.add(data);
    node.visitChildren(visit);
    return true;
  }

  visit(
    tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  return images;
}

void main() {
  for (final (fit, expected) in const [
    (null, Rect.fromLTWH(0, 0, 100, 50)),
    (BoxFit.contain, Rect.fromLTWH(25, 0, 50, 50)),
    (BoxFit.cover, Rect.fromLTWH(0, -25, 100, 100)),
  ]) {
    testWidgets('fit $fit controls actual painted child geometry', (
      tester,
    ) async {
      await tester.pumpWidget(_image(fit: fit));
      final source = tester.renderObject<RenderBox>(find.byKey(_source));
      final viewport = tester.renderObject<RenderBox>(find.byKey(_viewport));
      final painted = MatrixUtils.transformRect(
        source.getTransformTo(viewport),
        Offset.zero & source.size,
      );
      expect(painted, expected);
      expect(viewport.size, const Size(100, 50));
      expect(tester.takeException(), isNull);
    });
  }

  for (final decorative in [false, true]) {
    testWidgets('fitted image preserves decorative=$decorative semantics', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          _image(fit: BoxFit.cover, decorative: decorative),
        );
        final images = _images(tester);
        if (decorative) {
          expect(images, isEmpty);
        } else {
          expect(images, hasLength(1));
          expect(images.single.label, 'Accessible photo');
        }
        expect(find.bySemanticsLabel('Inner image'), findsNothing);
        expect(
          find.bySemanticsLabel('Accessible photo'),
          decorative ? findsNothing : findsOneWidget,
        );
      } finally {
        handle.dispose();
      }
    });
  }
}
