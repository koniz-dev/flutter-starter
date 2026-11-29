import 'package:material_ui/material_ui.dart';

class SignInForm extends StatelessWidget {
  const SignInForm({super.key});

  void _submit() {}

  @override
  Widget build(BuildContext context) {
    return FocusTraversalGroup(
      child: Column(
        children: [
          TextField(keyboardType: TextInputType.emailAddress),
          TextField(keyboardType: TextInputType.visiblePassword),
          ElevatedButton(onPressed: () => _submit()),
        ],
      ),
    );
  }
}
