import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../domain/today_dose.dart';

/// The coloured badge for a dose: Missed, Due now, Upcoming, Taken, Skipped.
StatusBadge doseBadge(TodayDose dose) => switch (dose.status) {
      DoseStatus.missed =>
        const StatusBadge(label: 'Missed', icon: Icons.error_outline_rounded, tone: BadgeTone.danger),
      DoseStatus.due => const StatusBadge(label: 'Due now', icon: Icons.hourglass_bottom_rounded),
      DoseStatus.upcoming => const StatusBadge(
          label: 'Upcoming', icon: Icons.schedule_rounded, tone: BadgeTone.neutral),
      DoseStatus.taken => StatusBadge(
          label: dose.takenAt == null ? 'Taken' : 'Taken at ${DateFormat.Hm().format(dose.takenAt!)}',
          icon: Icons.check_circle_outline_rounded,
        ),
      DoseStatus.skipped => const StatusBadge(
          label: 'Skipped', icon: Icons.remove_circle_outline_rounded, tone: BadgeTone.neutral),
    };

/// One dose in the day's schedule: time, status badge, name, details, and
/// "Mark as taken" (or "Undo" once it is logged).
class DoseRow extends StatelessWidget {
  const DoseRow({
    super.key,
    required this.dose,
    required this.busy,
    required this.onTake,
    required this.onUndo,
  });

  final TodayDose dose;
  final bool busy;
  final VoidCallback onTake;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = context.colors;
    final resolved = dose.status.isResolved;
    final missed = dose.status == DoseStatus.missed;

    final detail = switch (dose.status) {
      DoseStatus.skipped when dose.skipReason != null => 'Skipped · ${dose.skipReason}',
      _ => dose.detailLabel,
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: AppCard(
        selected: dose.status == DoseStatus.due,
        padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.md, AppSpace.sm, AppSpace.xs),
        child: AnimatedOpacity(
          duration: context.motion(const Duration(milliseconds: 200)),
          opacity: resolved ? 0.75 : 1,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      DateFormat.Hm().format(dose.scheduledAt),
                      style: text.titleLarge?.tabular.copyWith(color: missed ? c.danger : c.ink),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpace.sm),
                    child: doseBadge(dose),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.xs),
              Text(dose.name, style: text.titleMedium),
              const SizedBox(height: 2),
              Padding(
                padding: const EdgeInsets.only(right: AppSpace.sm),
                child: Text(
                  detail,
                  style: text.bodyMedium?.tabular,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: AnimatedSwitcher(
                  duration: context.motion(const Duration(milliseconds: 220)),
                  child: _control(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _control(BuildContext context) {
    if (busy) {
      return const SizedBox.square(
        key: ValueKey('busy'),
        dimension: 48,
        child: Center(
          child: SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    if (dose.status.isResolved) {
      return TextButton.icon(
        key: const ValueKey('resolved'),
        onPressed: onUndo,
        icon: const Icon(Icons.undo_rounded, size: 18),
        label: const Text('Undo'),
        style: TextButton.styleFrom(foregroundColor: context.colors.inkSecondary),
      );
    }
    return Tooltip(
      key: const ValueKey('open'),
      message: 'Mark ${dose.name} as taken',
      child: TextButton.icon(
        onPressed: onTake,
        icon: const Icon(Icons.check_rounded, size: 18),
        label: const Text('Mark as taken'),
      ),
    );
  }
}
