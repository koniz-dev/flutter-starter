import 'package:flutter_starter/shared/accessibility/accessibility_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
void main() {
 testWidgets('AccessibleImage fit affects paint geometry', (tester) async {
  Future<Rect> show(BoxFit fit) async {
   await tester.pumpWidget(MaterialApp(home: Scaffold(body: Center(child:
    AccessibleImage(width:100,height:50,fit:fit,semanticLabel:'image',
      image:const SizedBox(width:10,height:10,child:ColoredBox(key:ValueKey('paint'),color:Colors.red))),
   ))));
   final box=tester.renderObject<RenderBox>(find.byKey(const ValueKey('paint')));
   return MatrixUtils.transformRect(box.getTransformTo(null),Offset.zero & box.size);
  }
  final contain=await show(BoxFit.contain); final cover=await show(BoxFit.cover);
  print('contain=$contain cover=$cover');
  expect(contain,isNot(cover));
 });
}
