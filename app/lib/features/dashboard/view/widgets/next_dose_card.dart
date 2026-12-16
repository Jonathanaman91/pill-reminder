import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../core/widgets/medication_photo.dart';
import '../../domain/today_dose.dart';

/// The featured dose, with the screen's main "Mark as taken" button.
class NextDoseCard extends StatelessWidget {
  const NextDoseCard({
    super.key,
    required this.dose,
    required this.now,
    required this.busy,
    required this.onTake,
    required this.onSkip,
  });

  final TodayDose dose;
  final DateTime now;
  final bool busy;
  final VoidCallback onTake;
  final VoidCallback onSkip;

  String get _relative {
    final diff = dose.scheduledAt.difference(now);
    final mins = diff.inMinutes.abs();
    final span = mins < 60 ? '$mins min' : '${mins ~/ 60} h ${mins % 60} min';
    return switch (dose.status) {
      DoseStatus.upcoming => 'in $span',
      DoseStatus.due => diff.isNegative && mins >= 5 ? '$span late' : 'Due now',
      DoseStatus.missed => 'Missed · $span ago',
      _ => '',
    };
  }

  String get _label => switch (dose.status) {
        DoseStatus.upcoming => 'Next dose',
        DoseStatus.missed => 'Missed dose',
        _ => 'Dose due',
      };

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = context.colors;
    final isMissed = dose.status == DoseStatus.missed;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.alarm_rounded, size: 16, color: isMissed ? c.danger : c.accent),
                        const SizedBox(width: AppSpace.xs),
                        Text(_label, style: text.labelMedium?.copyWith(color: c.ink)),
                      ],
                    ),
                    const SizedBox(height: AppSpace.xs),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          DateFormat.Hm().format(dose.scheduledAt),
                          style: text.displaySmall?.tabular,
                        ),
                        const SizedBox(width: AppSpace.sm),
                        Flexible(
                          child: Text(
                            _relative,
                            style: text.labelMedium?.tabular.copyWith(
                              color: isMissed ? c.danger : c.accent,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpace.sm),
                    Text(dose.name, style: text.titleLarge),
                    const SizedBox(height: AppSpace.xs),
                    Text(dose.detailLabel, style: text.bodyMedium?.tabular),
                  ],
                ),
              ),
              if (dose.photo != null) ...[
                const SizedBox(width: AppSpace.md),
                MedicationPhoto(source: dose.photo!, radius: AppRadius.cardInner, size: 72),
              ],
            ],
          ),
          const SizedBox(height: AppSpace.lg),
          Row(
            children: [
              Expanded(
                child: GradientButton(
                  onPressed: busy ? null : onTake,
                  icon: AnimatedSwitcher(
                    duration: context.motion(const Duration(milliseconds: 180)),
                    child: busy
                        ? SizedBox.square(
                            key: const ValueKey('busy'),
                            dimension: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: c.inkSecondary),
                          )
                        : const Icon(Icons.check_rounded, key: ValueKey('idle')),
                  ),
                  child: Text(isMissed ? 'Mark as taken late' : 'Mark as taken'),
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              TextButton(
                onPressed: busy ? null : onSkip,
                child: const Text('Skip'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
