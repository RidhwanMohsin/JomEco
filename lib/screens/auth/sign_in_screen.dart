import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/account_api.dart';
import '../../state/auth_controller.dart';
import '../../theme/app_theme.dart';
import 'auth_layout.dart';
import 'register_screen.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<AuthController>().signIn(
        email: _email.text,
        password: _password.text,
      );
      // AuthGate shows the app once signed in.
    } on AccountApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = "Couldn't sign in. Try again.");
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      title: 'Welcome back',
      subtitle: 'Sign in to see your wallet and start charging.',
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LabeledField(
                label: 'Email',
                field: TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  autocorrect: false,
                  textInputAction: TextInputAction.next,
                  validator: AuthRules.email,
                  style: AppText.body,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.mail_outline_rounded),
                    hintText: 'you@example.com',
                  ),
                ),
              ),
              LabeledField(
                label: 'Password',
                field: PasswordField(
                  controller: _password,
                  validator: AuthRules.existingPassword,
                  autofillHint: AutofillHints.password,
                  onSubmitted: _submit,
                ),
              ),
            ],
          ),
        ),
        if (_error != null) AuthErrorBox(_error!),
        SubmitButton(label: 'Sign in', busy: _busy, onPressed: _submit),
        const SizedBox(height: AppSpace.s),
        OutlinedButton.icon(
          onPressed: _busy
              ? null
              : context.read<AuthController>().continueAsGuest,
          icon: const Icon(Icons.map_outlined),
          label: const Text('Browse map as guest'),
        ),
        const SizedBox(height: AppSpace.xl),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text('New to JomEco?', style: AppText.label),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const RegisterScreen(),
                      ),
                    ),
              child: const Text('Create an account'),
            ),
          ],
        ),
      ],
    );
  }
}
