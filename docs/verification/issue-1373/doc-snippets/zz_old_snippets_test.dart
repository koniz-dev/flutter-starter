import 'package:flutter_starter/shared/accessibility/accessibility_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) => const MaterialApp();
}

void main() {

  testWidgets('accessibility test', (tester) async {
    // Semantics are enabled by default in testWidgets
    await tester.pumpWidget(MyApp());
    
    // Verify semantics
    final semantics = tester.getSemantics(find.byType(ElevatedButton));
    expect(semantics?.label, isNotNull);
  });

  testWidgets('button has semantic label', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AccessibleButton(
          label: 'Submit',
          onPressed: () {},
        ),
      ),
    );
  
    final semantics = tester.getSemantics(find.byType(AccessibleButton));
    expect(semantics?.label, contains('Submit'));
  });
}
