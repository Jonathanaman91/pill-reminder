import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';
import 'app_widgets.dart';

/// The screen's primary button (green gradient). Shows a spinner while the
/// request runs.
class SubmitButton extends StatelessWidget {
  const SubmitButton({
    super.key,
    required this.label,
    required this.submitting,
    required this.onPressed,
  });

  final String label;
  final bool submitting;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return GradientButton(
      onPressed: submitting ? null : onPressed,
      child: AnimatedSwitcher(
        duration: context.motion(const Duration(milliseconds: 180)),
        child: submitting
            ? SizedBox.square(
                key: const ValueKey('busy'),
                dimension: 20,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: context.colors.inkSecondary),
              )
            : Text(label, key: const ValueKey('label')),
      ),
    );
  }
}
