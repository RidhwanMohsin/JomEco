import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/account_api.dart';
import '../../state/auth_controller.dart';
import '../auth/auth_layout.dart';

const String passwordChangedMessage =
    'Password changed. Other devices were signed out.';

/// Pops with true once the password has changed.
class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _new = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    super.dispose();
  }

  String? _validateNew(String? value) {
    final rule = AuthRules.newPassword(value);
    if (rule != null) return rule;
    if (value == _current.text) {
      return 'Choose a password different from your current one.';
    }
    return null;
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
      await context.read<AuthController>().changePassword(
        currentPassword: _current.text,
        newPassword: _new.text,
      );
      navigator.pop(true);
    } on AccountApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      title: 'Change password',
      subtitle:
          'You stay signed in here. Other phones signed in to this account '
          'will need the new password.',
      showBack: true,
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LabeledField(
                label: 'Current password',
                field: PasswordField(
                  key: const Key('current-password'),
                  controller: _current,
                  validator: AuthRules.existingPassword,
                  autofillHint: AutofillHints.password,
                ),
              ),
              LabeledField(
                label: 'New password',
                field: PasswordField(
                  key: const Key('new-password'),
                  controller: _new,
                  validator: _validateNew,
                  autofillHint: AutofillHints.newPassword,
                  onSubmitted: _submit,
                ),
              ),
            ],
          ),
        ),
        if (_error != null) AuthErrorBox(_error!),
        SubmitButton(label: 'Change password', busy: _busy, onPressed: _submit),
      ],
    );
  }
}
