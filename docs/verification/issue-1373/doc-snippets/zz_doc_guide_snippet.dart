import 'package:material_ui/material_ui.dart';

class SignInForm extends StatelessWidget {
  const SignInForm({super.key});

  void _submit() {}

  @override
  Widget build(BuildContext context) {
    return FocusTraversalGroup(
      child: Column(
        children: [
          const TextField(keyboardType: TextInputType.emailAddress),
          const TextField(keyboardType: TextInputType.visiblePassword),
          ElevatedButton(onPressed: _submit, child: const Text('Sign in')),
        ],
      ),
    );
  }
}
