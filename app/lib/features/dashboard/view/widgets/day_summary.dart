import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../domain/dashboard_snapshot.dart';

/// The gradient card at the top of Today: date, a ring showing how much of
/// today is done, the headline and the streak.
class DaySummary extends StatelessWidget {
  const DaySummary({
    super.key,
    required this.snapshot,
    required this.onOpenAccount,
  });

  final DashboardSnapshot snapshot;
  final VoidCallback onOpenAccount;

  String get _headline {
    final s = snapshot;
    if (s.total == 0) return 'Nothing scheduled today';
    if (s.dayComplete) return 'All doses taken';
    if (s.remaining == 0) return 'No doses left today';
    return s.remaining == 1 ? '1 dose left today' : '${s.remaining} doses left today';
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final white = Colors.white.withValues(alpha: 0.85);

    return GradientHeader(
      padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.sm, AppSpace.xs, AppSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  DateFormat('EEEE, d MMMM').format(snapshot.now),
                  style: text.labelMedium?.tabular.copyWith(color: white),
                ),
              ),
              IconButton(
                onPressed: onOpenAccount,
                tooltip: 'Account',
                icon: const Icon(Icons.account_circle_outlined, color: Colors.white),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: AppSpace.md),
            child: Row(
              children: [
                _ProgressRing(snapshot: snapshot),
                const SizedBox(width: AppSpace.lg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _headline,
                        style: text.titleLarge?.tabular.copyWith(color: Colors.white),
                      ),
                      if (snapshot.total > 0) ...[
                        const SizedBox(height: 2),
                        Text(
                          '${snapshot.takenCount} of ${snapshot.total} taken',
                          style: text.labelMedium?.tabular.copyWith(color: white),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (snapshot.total > 0 && snapshot.streakAsOf != null) ...[
            const SizedBox(height: AppSpace.md),
            _StreakRow(snapshot: snapshot),
          ],
        ],
      ),
    );
  }
}

class _ProgressRing extends StatelessWidget {
  const _ProgressRing({required this.snapshot});

  final DashboardSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final percent = (snapshot.progress * 100).round();
    return SizedBox.square(
      dimension: 64,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: snapshot.progress),
        duration: context.motion(const Duration(milliseconds: 450)),
        curve: Curves.easeOutCubic,
        builder: (context, value, _) => Stack(
          fit: StackFit.expand,
          children: [
            CircularProgressIndicator(
              value: value,
              strokeWidth: 6,
              color: Colors.white,
              backgroundColor: Colors.white.withValues(alpha: 0.25),
              strokeCap: StrokeCap.round,
              // Flutter requires a progress value to be a number (a
              // percentage), so the count goes in the label.
              semanticsLabel: 'Doses taken today: ${snapshot.takenCount} of ${snapshot.total}',
              semanticsValue: '$percent',
            ),
            Center(
              child: Text(
                '$percent%',
                style: Theme.of(context)
                    .textTheme
                    .titleSmall
                    ?.tabular
                    .copyWith(color: Colors.white, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StreakRow extends StatelessWidget {
  const _StreakRow({required this.snapshot});

  final DashboardSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final streak = snapshot.currentStreak;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs + 2),
      margin: const EdgeInsets.only(right: AppSpace.md),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.full)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.local_fire_department_rounded, size: 18, color: context.colors.highlight),
          const SizedBox(width: AppSpace.xs + 2),
          Flexible(
            child: Text(
              streak > 0 ? '$streak-day streak' : 'Take every dose today to start a streak',
              style: text.titleSmall?.tabular.copyWith(color: Colors.white),
            ),
          ),
          if (snapshot.best > 0 && streak > 0) ...[
            const SizedBox(width: AppSpace.sm),
            Text(
              'Best ${snapshot.best}',
              style: text.labelMedium?.tabular
                  .copyWith(color: Colors.white.withValues(alpha: 0.85)),
            ),
          ],
        ],
      ),
    );
  }
}
