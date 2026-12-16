import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/validation/validators.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../../core/widgets/submit_button.dart';
import '../../../core/widgets/waiting_hint.dart';
import '../bloc/auth_bloc.dart';
import '../bloc/auth_form_cubit.dart';
import '../data/auth_repository.dart';
import 'widgets/auth_widgets.dart';

/// Change the account's password.
///
/// * From the Profile tab ([mustChange] false): the user types their current
///   password and a new one.
/// * After logging in with a temporary password from the admin ([mustChange]
///   true): AuthGate shows this instead of the app until a new password is
///   saved. The only other way out is logging out.
///
/// On success the server ends every other session, this phone gets new
/// tokens, and the user sees a "Password changed" message.
class ChangePasswordScreen extends StatelessWidget {
  const ChangePasswordScreen({super.key, this.mustChange = false});

  static const changedMessage = 'Password changed · other devices were logged out';

  final bool mustChange;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => AuthFormCubit(context.read<AuthRepository>()),
      child: _ChangePasswordView(mustChange: mustChange),
    );
  }
}

class _ChangePasswordView extends StatefulWidget {
  const _ChangePasswordView({required this.mustChange});

  final bool mustChange;

  @override
  State<_ChangePasswordView> createState() => _ChangePasswordViewState();
}

class _ChangePasswordViewState extends State<_ChangePasswordView> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  var _autovalidate = AutovalidateMode.disabled;

  @override
  void dispose() {
    _current.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _autovalidate = AutovalidateMode.onUserInteraction);
    if (!_formKey.currentState!.validate()) return;

    final user = await context
        .read<AuthFormCubit>()
        .changePassword(currentPassword: _current.text, newPassword: _password.text);
    if (user == null || !mounted) return;
    TextInput.finishAutofillContext(); // offers to save the new password
    if (widget.mustChange) {
      // AuthGate swaps this screen for the app and shows the message.
      context.read<AuthBloc>().add(AuthLoggedIn(user, notice: ChangePasswordScreen.changedMessage));
    } else {
      // Same user, so AuthGate keeps the app as it is; the Profile tab shows
      // the message once this screen has closed.
      context.read<AuthBloc>().add(AuthLoggedIn(user));
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final form = context.watch<AuthFormCubit>().state;
    final cubit = context.read<AuthFormCubit>();

    final fields = <Widget>[
      AutofillGroup(
        child: Form(
          key: _formKey,
          autovalidateMode: _autovalidate,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PasswordField(
                controller: _current,
                label: widget.mustChange ? 'Temporary password' : 'Current password',
                validator: Validators.passwordPresent,
                serverError: form.fieldErrors['currentPassword'],
                textInputAction: TextInputAction.next,
                onChanged: (_) => cubit.clearFieldError('currentPassword'),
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
                onSubmitted: (_) => _submit(),
              ),
            ],
          ),
        ),
      ),
      FormErrorText(form.error),
      const SizedBox(height: AppSpace.xl),
      SubmitButton(label: 'Save new password', submitting: form.submitting, onPressed: _submit),
      WaitingHint(active: form.submitting),
    ];

    if (widget.mustChange) {
      return AuthLayout(
        title: 'Choose a new password',
        subtitle: 'You logged in with a temporary password from the admin. '
            'Choose your own password to continue.',
        children: [
          ...fields,
          const SizedBox(height: AppSpace.sm),
          TextButton(
            onPressed: form.submitting
                ? null
                : () => context.read<AuthBloc>().add(const AuthLogoutRequested()),
            child: const Text('Log out'),
          ),
        ],
      );
    }

    return Scaffold(
      appBar: const GradientAppBar(title: Text('Change password')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.screen),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'After the change, other phones logged in to this account '
                    'are logged out.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpace.xl),
                  ...fields,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
