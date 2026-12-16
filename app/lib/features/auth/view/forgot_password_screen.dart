import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/validation/validators.dart';
import '../../../core/widgets/submit_button.dart';
import '../../../core/widgets/waiting_hint.dart';
import '../bloc/auth_form_cubit.dart';
import '../data/auth_repository.dart';
import 'widgets/auth_widgets.dart';

/// "Forgot password?" from the login screen, in two steps:
///   1. The user types their email; the server emails a 6-digit code and a
///      reset link (the link opens a web page, for people away from the app).
///   2. The user types the code and a new password here.
/// The screen closes with the email once the password has been changed, and
/// the login screen then asks the user to log in with the new password.
class ForgotPasswordScreen extends StatelessWidget {
  const ForgotPasswordScreen({super.key, this.initialEmail = ''});

  /// What was already typed on the login screen, so it needn't be typed twice.
  final String initialEmail;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => AuthFormCubit(context.read<AuthRepository>()),
      child: _ForgotPasswordForm(initialEmail: initialEmail),
    );
  }
}

class _ForgotPasswordForm extends StatefulWidget {
  const _ForgotPasswordForm({required this.initialEmail});

  final String initialEmail;

  @override
  State<_ForgotPasswordForm> createState() => _ForgotPasswordFormState();
}

class _ForgotPasswordFormState extends State<_ForgotPasswordForm> {
  final _emailKey = GlobalKey<FormState>();
  final _resetKey = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.initialEmail.trim());
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  var _autovalidate = AutovalidateMode.disabled;

  /// False: asking for the email. True: the code has been sent.
  var _codeSent = false;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _sendCode() async {
    FocusScope.of(context).unfocus();
    setState(() => _autovalidate = AutovalidateMode.onUserInteraction);
    // On step 2 ("Send a new code") the email is already checked.
    if (!_codeSent && !_emailKey.currentState!.validate()) return;

    final message =
        await context.read<AuthFormCubit>().requestPasswordReset(email: _email.text);
    if (message == null || !mounted) return;
    setState(() {
      _codeSent = true;
      _autovalidate = AutovalidateMode.disabled;
    });
    _showMessage(message);
  }

  Future<void> _savePassword() async {
    FocusScope.of(context).unfocus();
    setState(() => _autovalidate = AutovalidateMode.onUserInteraction);
    if (!_resetKey.currentState!.validate()) return;

    final message = await context.read<AuthFormCubit>().resetPassword(
          email: _email.text,
          code: _code.text,
          newPassword: _password.text,
        );
    if (message == null || !mounted) return;
    TextInput.finishAutofillContext(); // offers to save the new password
    Navigator.of(context).pop(_email.text.trim());
  }

  void _changeEmail() {
    _code.clear();
    _password.clear();
    _confirm.clear();
    setState(() {
      _codeSent = false;
      _autovalidate = AutovalidateMode.disabled;
    });
  }

  @override
  Widget build(BuildContext context) {
    final form = context.watch<AuthFormCubit>().state;
    final cubit = context.read<AuthFormCubit>();

    if (!_codeSent) {
      return AuthLayout(
        showBack: true,
        title: 'Forgot password',
        subtitle: 'Type the email you signed up with. We will email you a '
            '6-digit code and a link to choose a new password.',
        children: [
          Form(
            key: _emailKey,
            autovalidateMode: _autovalidate,
            child: TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.email],
              autocorrect: false,
              validator: Validators.email,
              forceErrorText: form.fieldErrors['email'],
              onChanged: (_) => cubit.clearFieldError('email'),
              onFieldSubmitted: (_) => _sendCode(),
              decoration: const InputDecoration(
                labelText: 'Email',
                prefixIcon: Icon(Icons.mail_outline_rounded),
              ),
            ),
          ),
          FormErrorText(form.error),
          const SizedBox(height: AppSpace.xl),
          SubmitButton(label: 'Send reset code', submitting: form.submitting, onPressed: _sendCode),
          WaitingHint(active: form.submitting),
          const SizedBox(height: AppSpace.sm),
          TextButton(
            onPressed: form.submitting ? null : () => Navigator.of(context).pop(),
            child: const Text('Back to log in'),
          ),
        ],
      );
    }

    return AuthLayout(
      showBack: true,
      title: 'Choose a new password',
      subtitle: 'We sent a 6-digit code to ${_email.text.trim()}. It works for '
          '30 minutes. You can also open the link in the email instead.',
      children: [
        AutofillGroup(
          child: Form(
            key: _resetKey,
            autovalidateMode: _autovalidate,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _code,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],
                  style: Theme.of(context).textTheme.titleMedium?.tabular,
                  validator: Validators.resetCode,
                  forceErrorText: form.fieldErrors['code'],
                  onChanged: (_) => cubit.clearFieldError('code'),
                  decoration: const InputDecoration(
                    labelText: 'Code from the email',
                    prefixIcon: Icon(Icons.pin_outlined),
                  ),
                ),
                const SizedBox(height: AppSpace.lg),
                PasswordField(
                  controller: _password,
                  label: 'New password',
                  helperText: 'At least 8 characters, with a letter and a number',
                  validator: Validators.newPassword,
                  serverError: form.fieldErrors['newPassword'],
                  autofillHints: const [AutofillHints.newPassword],
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => cubit.clearFieldError('newPassword'),
                ),
                const SizedBox(height: AppSpace.lg),
                PasswordField(
                  controller: _confirm,
                  label: 'Confirm new password',
                  validator: Validators.matches(() => _password.text),
                  autofillHints: const [AutofillHints.newPassword],
                  onSubmitted: (_) => _savePassword(),
                ),
              ],
            ),
          ),
        ),
        FormErrorText(form.error),
        const SizedBox(height: AppSpace.xl),
        SubmitButton(
            label: 'Save new password', submitting: form.submitting, onPressed: _savePassword),
        WaitingHint(active: form.submitting),
        const SizedBox(height: AppSpace.sm),
        TextButton(
          onPressed: form.submitting ? null : _sendCode,
          child: const Text('Send a new code'),
        ),
        TextButton(
          onPressed: form.submitting ? null : _changeEmail,
          child: const Text('Use a different email'),
        ),
      ],
    );
  }
}
