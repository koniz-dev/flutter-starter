import 'package:flutter_starter/shared/accessibility/accessibility_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/pump_app.dart';

void main() {
  testWidgets('accessibility test', (tester) async {
    await pumpApp(tester, AccessibleButton(label: 'Submit', onPressed: () {}));

    final semantics = tester.getSemantics(find.byType(AccessibleButton));
    expect(semantics.label, contains('Submit'));
  });
}
