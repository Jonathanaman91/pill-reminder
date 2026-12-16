import 'package:flutter/material.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_widgets.dart';
import 'widgets/auth_widgets.dart';

/// "Forgot password?" on the login screen. The app sends no email: the
/// group's admin gives the user a temporary password from the Web Admin
/// panel (Users → the user → Reset password), and the app asks for a new
/// password right after the user logs in with it.
class ForgotPasswordScreen extends StatelessWidget {
  const ForgotPasswordScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      showBack: true,
      title: 'Forgot password',
      subtitle: 'An admin can give you a temporary password. Here is how.',
      children: [
        const AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Step(
                number: 1,
                text: 'Contact the Pill Reminder admin and tell them the email '
                    'you signed up with.',
              ),
              SizedBox(height: AppSpace.lg),
              _Step(
                number: 2,
                text: 'The admin gives you a temporary password. Your old '
                    'password stops working.',
              ),
              SizedBox(height: AppSpace.lg),
              _Step(
                number: 3,
                text: 'Log in with your email and the temporary password. The '
                    'app then asks you to choose a new password.',
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.lg),
        Text(
          'Your medications stay on this phone and in your account, so '
          'nothing is lost.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: AppSpace.xl),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Back to log in'),
        ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.text});

  final int number;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 14,
          backgroundColor: colors.accent,
          child: Text('$number',
              style: textTheme.labelLarge?.copyWith(color: Colors.white).tabular),
        ),
        const SizedBox(width: AppSpace.md),
        Expanded(child: Text(text, style: textTheme.bodyLarge)),
      ],
    );
  }
}
