import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/account_api.dart';
import '../../state/auth_controller.dart';
import '../../theme/app_theme.dart';
import '../../widgets/sample_badge.dart';
import 'auth_layout.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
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
    final navigator = Navigator.of(context);
    try {
      await context.read<AuthController>().register(
        name: _name.text,
        email: _email.text,
        password: _password.text,
      );
      // AuthGate now shows the app underneath; close this screen.
      navigator.popUntil((route) => route.isFirst);
    } on AccountApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = "Couldn't create the account. Try again.");
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      showBack: true,
      title: 'Create account',
      subtitle: 'Your wallet and charging sessions stay with your account.',
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LabeledField(
                label: 'Name',
                field: TextFormField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.name],
                  textInputAction: TextInputAction.next,
                  validator: AuthRules.name,
                  style: AppText.body,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.person_outline_rounded),
                  ),
                ),
              ),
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
                  validator: AuthRules.newPassword,
                  autofillHint: AutofillHints.newPassword,
                  onSubmitted: _submit,
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(bottom: AppSpace.l),
                child: Text('At least 8 characters.', style: AppText.caption),
              ),
            ],
          ),
        ),
        if (_error != null) AuthErrorBox(_error!),
        SubmitButton(label: 'Create account', busy: _busy, onPressed: _submit),
        const SizedBox(height: AppSpace.l),
        const Center(
          child: SampleBadge(
            label: 'New wallets start at RM0.00. Top-ups use sample money.',
          ),
        ),
      ],
    );
  }
}
