import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/validation/validators.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/submit_button.dart';
import '../../../core/widgets/waiting_hint.dart';
import '../bloc/auth_bloc.dart';
import '../bloc/auth_form_cubit.dart';
import '../data/auth_repository.dart';
import 'forgot_password_screen.dart';
import 'register_screen.dart';
import 'widgets/auth_widgets.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key, this.fromGuest = false});

  /// Opened by a guest from the account sheet: has a back button, no guest
  /// option, and keeps the medications already on this phone.
  final bool fromGuest;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => AuthFormCubit(context.read<AuthRepository>()),
      child: _LoginForm(fromGuest: fromGuest),
    );
  }
}

class _LoginForm extends StatefulWidget {
  const _LoginForm({required this.fromGuest});

  final bool fromGuest;

  @override
  State<_LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<_LoginForm> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  var _autovalidate = AutovalidateMode.disabled;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    // After the first attempt, re-check each field as the user types.
    setState(() => _autovalidate = AutovalidateMode.onUserInteraction);
    if (!_formKey.currentState!.validate()) return;

    final user = await context
        .read<AuthFormCubit>()
        .logIn(email: _email.text, password: _password.text);
    if (user != null && mounted) {
      TextInput.finishAutofillContext(); // offers to save the password
      context.read<AuthBloc>().add(AuthLoggedIn(user,
          notice: widget.fromGuest
              ? 'Logged in · the medications on this phone were added to your account'
              : null));
    }
  }

  // AuthRepository and AuthBloc sit above MaterialApp, so every route sees them.
  void _openRegister() {
    final route = MaterialPageRoute<void>(
        builder: (_) => RegisterScreen(fromGuest: widget.fromGuest));
    // A guest swaps between the two forms instead of stacking them up.
    widget.fromGuest
        ? Navigator.of(context).pushReplacement(route)
        : Navigator.of(context).push(route);
  }

  Future<void> _openForgotPassword() async {
    final messenger = ScaffoldMessenger.of(context);
    final email = await Navigator.of(context).push<String>(MaterialPageRoute(
        builder: (_) => ForgotPasswordScreen(initialEmail: _email.text)));
    if (email == null || !mounted) return; // closed without changing anything
    _email.text = email;
    _password.clear();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(
          content: Text('Password changed. Log in with your new password.')));
  }

  /// Second step: guest mode keeps nothing on the server, so say so first.
  Future<void> _continueAsGuest() async {
    final auth = context.read<AuthBloc>();
    final confirmed = await showConfirmDialog(
      context,
      title: 'Use without an account?',
      message: 'Your medications and reminders are saved on this phone only. '
          'If the phone is lost, reset or the app is removed, they are gone.\n\n'
          'You can create an account later to back them up.',
      confirmLabel: 'Continue as guest',
      cancelLabel: 'Go back',
      style: ConfirmStyle.neutral,
    );
    if (confirmed) auth.add(const AuthGuestRequested());
  }

  @override
  Widget build(BuildContext context) {
    final form = context.watch<AuthFormCubit>().state;
    final cubit = context.read<AuthFormCubit>();

    return AuthLayout(
      showBack: widget.fromGuest,
      title: 'Log in',
      subtitle: widget.fromGuest
          ? 'The medications on this phone will be added to your account.'
          : 'Your schedule is saved on this phone, so reminders keep '
              'working when you have no signal.',
      children: [
        AutofillGroup(
          child: Form(
            key: _formKey,
            autovalidateMode: _autovalidate,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  autocorrect: false,
                  validator: Validators.email,
                  forceErrorText: form.fieldErrors['email'],
                  onChanged: (_) => cubit.clearFieldError('email'),
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.mail_outline_rounded),
                  ),
                ),
                const SizedBox(height: AppSpace.lg),
                PasswordField(
                  controller: _password,
                  label: 'Password',
                  validator: Validators.passwordPresent,
                  serverError: form.fieldErrors['password'],
                  onChanged: (_) => cubit.clearFieldError('password'),
                  onSubmitted: (_) => _submit(),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: form.submitting ? null : _openForgotPassword,
                    child: const Text('Forgot password?'),
                  ),
                ),
              ],
            ),
          ),
        ),
        FormErrorText(form.error),
        const SizedBox(height: AppSpace.xl),
        SubmitButton(label: 'Log in', submitting: form.submitting, onPressed: _submit),
        WaitingHint(active: form.submitting),
        const SizedBox(height: AppSpace.sm),
        TextButton(
          onPressed: form.submitting ? null : _openRegister,
          child: const Text('Create an account'),
        ),
        if (!widget.fromGuest)
          TextButton(
            onPressed: form.submitting ? null : _continueAsGuest,
            child: const Text('Continue without an account'),
          ),
      ],
    );
  }
}
