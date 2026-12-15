import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/account_api.dart';
import '../../state/auth_controller.dart';
import '../../theme/app_theme.dart';
import '../auth/auth_layout.dart';

const String deleteAccountLabel = 'Delete my account';

/// Deletes the account after the password is confirmed, then returns to
/// the sign-in screen.
class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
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
      await context.read<AuthController>().deleteAccount(
        password: _password.text,
      );
      // Signed out now: AuthGate shows sign-in under this page.
      navigator.popUntil((route) => route.isFirst);
    } on AccountApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = context.read<AuthController>().user?.email;
    return AuthLayout(
      title: 'Delete account',
      subtitle:
          'This permanently deletes ${email ?? 'your account'}, its wallet '
          'balance and history, and your saved stations. It cannot be undone.',
      showBack: true,
      children: [
        Form(
          key: _form,
          child: LabeledField(
            label: 'Enter your password to confirm',
            field: PasswordField(
              controller: _password,
              validator: AuthRules.existingPassword,
              autofillHint: AutofillHints.password,
              onSubmitted: _submit,
            ),
          ),
        ),
        if (_error != null) AuthErrorBox(_error!),
        FilledButton(
          onPressed: _busy ? null : _submit,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.danger,
            foregroundColor: AppColors.ink,
          ),
          child: _busy
              ? const SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: AppColors.ink,
                  ),
                )
              : const Text(deleteAccountLabel),
        ),
        const SizedBox(height: AppSpace.s),
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Keep my account'),
        ),
      ],
    );
  }
}
