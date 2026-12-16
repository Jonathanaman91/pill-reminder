import 'package:flutter/material.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../settings/view/reading_settings_screen.dart';

/// Shared layout for the login and register screens: the Reading settings
/// link, the brand card, a headline, a short line of help text, the form,
/// and the Dark mode switch — capped in width so it also looks right on tablets.
class AuthLayout extends StatelessWidget {
  const AuthLayout({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
    this.showBack = false,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: showBack
          ? AppBar(backgroundColor: Colors.transparent, scrolledUnderElevation: 0)
          : null,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
                AppSpace.screen, AppSpace.sm, AppSpace.screen, AppSpace.xxl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Align(alignment: Alignment.centerRight, child: ReadingSettingsLink()),
                  const SizedBox(height: AppSpace.xs),
                  const _BrandCard(),
                  const SizedBox(height: AppSpace.xl),
                  Text(title, style: text.headlineMedium),
                  const SizedBox(height: AppSpace.sm),
                  Text(subtitle, style: text.bodyMedium),
                  const SizedBox(height: AppSpace.xl),
                  ...children,
                  const SizedBox(height: AppSpace.lg),
                  const DarkModeTile(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The "Pill Reminder" gradient card with the app's pill mark.
class _BrandCard extends StatelessWidget {
  const _BrandCard();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      header: true,
      label: 'Pill Reminder',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.lg),
        decoration: BoxDecoration(
          gradient: context.colors.brandGradient,
          borderRadius: const BorderRadius.all(Radius.circular(AppRadius.card)),
        ),
        child: ExcludeSemantics(
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.medication_rounded, color: Colors.white, size: 30),
              ),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: Text(
                  'Pill Reminder',
                  style: text.headlineMedium?.copyWith(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Password box with a show/hide button.
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    required this.label,
    required this.validator,
    this.helperText,
    this.serverError,
    this.autofillHints = const [AutofillHints.password],
    this.textInputAction = TextInputAction.done,
    this.onChanged,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final String? Function(String?) validator;
  final String? helperText;
  final String? serverError;
  final Iterable<String> autofillHints;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      obscureText: _hidden,
      enableSuggestions: false,
      autocorrect: false,
      autofillHints: widget.autofillHints,
      textInputAction: widget.textInputAction,
      validator: widget.validator,
      forceErrorText: widget.serverError,
      onChanged: widget.onChanged,
      onFieldSubmitted: widget.onSubmitted,
      decoration: InputDecoration(
        labelText: widget.label,
        helperText: widget.helperText,
        prefixIcon: const Icon(Icons.lock_outline_rounded),
        suffixIcon: IconButton(
          onPressed: () => setState(() => _hidden = !_hidden),
          tooltip: _hidden ? 'Show password' : 'Hide password',
          icon: Icon(_hidden ? Icons.visibility_rounded : Icons.visibility_off_rounded),
        ),
      ),
    );
  }
}

/// A general error (wrong password, no internet) shown right above the button,
/// where the user is already looking.
class FormErrorText extends StatelessWidget {
  const FormErrorText(this.message, {super.key});

  final String? message;

  @override
  Widget build(BuildContext context) {
    final danger = context.colors.danger;
    final style = Theme.of(context).textTheme.bodyMedium?.copyWith(color: danger);
    return AnimatedSize(
      duration: const Duration(milliseconds: 200),
      alignment: Alignment.topCenter,
      child: message == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(top: AppSpace.lg),
              child: Semantics(
                liveRegion: true, // read aloud by TalkBack when it appears
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1), // align icon with first text line
                      child: Icon(Icons.error_outline_rounded, size: 18, color: danger),
                    ),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(child: Text(message!, style: style)),
                  ],
                ),
              ),
            ),
    );
  }
}
