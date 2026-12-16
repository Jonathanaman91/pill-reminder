import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../../core/widgets/message_view.dart';
import '../../dashboard/view/widgets/dose_row.dart';
import '../../dashboard/data/dashboard_repository.dart';
import '../../dashboard/domain/today_dose.dart';
import '../bloc/history_cubit.dart';

/// The History tab: how well the last 30 days went, day by day, so the user
/// (or their doctor) can see which doses were taken, skipped or missed.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => HistoryCubit(context.read<DashboardRepository>()),
      child: const _HistoryView(),
    );
  }
}

enum _Filter {
  all('All'),
  taken('Taken'),
  skipped('Skipped'),
  missed('Missed');

  const _Filter(this.label);
  final String label;

  bool matches(TodayDose d) => switch (this) {
        all => true,
        taken => d.status == DoseStatus.taken,
        skipped => d.status == DoseStatus.skipped,
        missed => d.status == DoseStatus.missed,
      };
}

class _HistoryView extends StatefulWidget {
  const _HistoryView();

  @override
  State<_HistoryView> createState() => _HistoryViewState();
}

class _HistoryViewState extends State<_HistoryView> {
  int _range = 30; // 7 or 30 days
  var _filter = _Filter.all;
  final _expanded = <DateTime>{};
  bool _expandedFirst = false;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: BlocBuilder<HistoryCubit, HistoryState>(
          builder: (context, state) {
            if (state.status == HistoryStatus.loading) {
              return const Center(child: CircularProgressIndicator());
            }
            if (state.status == HistoryStatus.failure) {
              return MessageView(
                icon: Icons.error_outline_rounded,
                title: 'Couldn’t open your history',
                body: 'It is still saved on this phone. Please try again.',
                actionLabel: 'Try again',
                actionIcon: Icons.refresh_rounded,
                onAction: context.read<HistoryCubit>().load,
              );
            }

            final now = DateTime.now();
            final today = DateTime(now.year, now.month, now.day);
            final week = state.summaryFor(7, now);
            final month = state.summaryFor(30, now);
            final from = DateTime(today.year, today.month, today.day - _range);
            final to = today.subtract(const Duration(days: 1));
            final inRange = [for (final d in state.days) if (!d.day.isBefore(from)) d];
            int count(_Filter f) => inRange.fold(0, (n, d) => n + d.doses.where(f.matches).length);
            final shown = [
              for (final d in inRange)
                if (d.doses.any(_filter.matches)) d,
            ];
            // The newest day starts open, once.
            if (!_expandedFirst && state.days.isNotEmpty) {
              _expanded.add(state.days.first.day);
              _expandedFirst = true;
            }

            return ListView(
              padding: EdgeInsets.fromLTRB(AppSpace.screen, AppSpace.md, AppSpace.screen,
                  AppSpace.section + MediaQuery.paddingOf(context).bottom),
              children: [
                GradientHeader(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('History', style: text.headlineMedium?.copyWith(color: Colors.white)),
                      const SizedBox(height: 2),
                      Text(
                        '${DateFormat('d MMM').format(from)} – ${DateFormat('d MMM').format(to)}',
                        style: text.labelMedium?.tabular
                            .copyWith(color: Colors.white.withValues(alpha: 0.85)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpace.md),
                if (state.days.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpace.xxl),
                    child: Text(
                      'Your past doses will show here from tomorrow.',
                      style: text.bodyLarge,
                      textAlign: TextAlign.center,
                    ),
                  )
                else ...[
                  Row(
                    children: [
                      Expanded(
                        child: _SummaryCard(
                          label: 'Last 7 days',
                          summary: week,
                          selected: _range == 7,
                          onTap: () => setState(() => _range = 7),
                        ),
                      ),
                      const SizedBox(width: AppSpace.md),
                      Expanded(
                        child: _SummaryCard(
                          label: 'Last 30 days',
                          summary: month,
                          selected: _range == 30,
                          onTap: () => setState(() => _range = 30),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.xl),
                  Text('Dose history', style: text.titleLarge),
                  const SizedBox(height: AppSpace.md),
                  FilterChipsRow<_Filter>(
                    values: _Filter.values,
                    selected: _filter,
                    label: (f) => '${f.label} (${count(f)})',
                    onSelected: (f) => setState(() => _filter = f),
                  ),
                  const SizedBox(height: AppSpace.md),
                  if (shown.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: AppSpace.xl),
                      child: Text(
                        'No ${_filter.label.toLowerCase()} doses in the last $_range days.',
                        style: text.bodyMedium,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  for (final day in shown)
                    _DayCard(
                      key: ValueKey(day.day),
                      day: day,
                      filter: _filter,
                      expanded: _expanded.contains(day.day),
                      onToggle: () => setState(() {
                        if (!_expanded.remove(day.day)) _expanded.add(day.day);
                      }),
                    ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.label,
    required this.summary,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final AdherenceSummary summary;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = context.colors;
    final percent = summary.percent;

    return Semantics(
      selected: selected,
      button: true,
      child: AppCard(
        selected: selected,
        color: selected ? c.accentSoft : null,
        onTap: onTap,
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(label, style: text.labelMedium?.copyWith(color: c.ink))),
                Icon(
                  selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                  size: 18,
                  color: selected ? c.accent : c.inkTertiary,
                ),
              ],
            ),
            const SizedBox(height: AppSpace.xs),
            Text(
              percent == null ? '—' : '$percent%',
              style: text.headlineMedium?.tabular.copyWith(color: c.accent),
            ),
            const SizedBox(height: AppSpace.sm),
            LinearProgressIndicator(
              value: summary.total == 0 ? 0 : summary.taken / summary.total,
              minHeight: 6,
              borderRadius: const BorderRadius.all(Radius.circular(AppRadius.full)),
              semanticsLabel: '$label: ${summary.taken} of ${summary.total} taken',
              semanticsValue: '${percent ?? 0}',
            ),
            const SizedBox(height: AppSpace.sm),
            Text(
              '${summary.taken} of ${summary.total} taken',
              style: text.labelMedium?.tabular,
            ),
          ],
        ),
      ),
    );
  }
}

class _DayCard extends StatelessWidget {
  const _DayCard({
    super.key,
    required this.day,
    required this.filter,
    required this.expanded,
    required this.onToggle,
  });

  final DoseDay day;
  final _Filter filter;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = context.colors;
    final summary = AdherenceSummary.of(day.doses);
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final isYesterday = day.day.year == yesterday.year &&
        day.day.month == yesterday.month &&
        day.day.day == yesterday.day;
    final doses = day.doses.where(filter.matches).toList();

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: AppCard(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: onToggle,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.md, AppSpace.md, AppSpace.md),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isYesterday ? 'Yesterday' : DateFormat('EEEE, d MMM').format(day.day),
                            style: text.titleSmall,
                          ),
                          const SizedBox(height: 2),
                          Text('${summary.taken} of ${summary.total} taken',
                              style: text.labelMedium?.tabular),
                        ],
                      ),
                    ),
                    Icon(
                      expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                      color: c.inkSecondary,
                      semanticLabel: expanded ? 'Hide doses' : 'Show doses',
                    ),
                  ],
                ),
              ),
            ),
            AnimatedSize(
              duration: context.motion(const Duration(milliseconds: 200)),
              alignment: Alignment.topCenter,
              child: !expanded
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(AppSpace.lg, 0, AppSpace.md, AppSpace.sm),
                      child: Column(
                        children: [for (final dose in doses) _HistoryRow(dose: dose)],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.dose});

  final TodayDose dose;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = context.colors;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(DateFormat.Hm().format(dose.scheduledAt), style: text.titleSmall?.tabular),
                const SizedBox(height: 2),
                Text(dose.name, style: text.titleMedium),
                if (dose.status == DoseStatus.skipped && dose.skipReason != null) ...[
                  const SizedBox(height: 2),
                  Text('Reason: ${dose.skipReason}',
                      style: text.bodyMedium?.copyWith(color: c.inkSecondary)),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          doseBadge(dose),
        ],
      ),
    );
  }
}
