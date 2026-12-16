import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/message_view.dart';
import '../../reminders/view/reminder_banner.dart';
import '../bloc/dashboard_bloc.dart';
import '../data/dashboard_repository.dart';
import '../domain/dashboard_snapshot.dart';
import '../domain/today_dose.dart';
import 'widgets/dashboard_skeleton.dart';
import 'widgets/day_summary.dart';
import 'widgets/dose_row.dart';
import 'widgets/events_carousel.dart';
import 'widgets/next_dose_card.dart';
import 'widgets/skip_reason_sheet.dart';
import 'widgets/sync_status_line.dart';

/// Entry point: creates the BLoC for this screen.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.onAddMedication,
    required this.onOpenAccount,
  });

  final VoidCallback onAddMedication;
  final VoidCallback onOpenAccount;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => DashboardBloc(repository: context.read<DashboardRepository>())
        ..add(const DashboardStarted()),
      child: DashboardView(onAddMedication: onAddMedication, onOpenAccount: onOpenAccount),
    );
  }
}

/// The View in MVVM terms: it only draws state and forwards taps as events.
class DashboardView extends StatelessWidget {
  const DashboardView({
    super.key,
    required this.onAddMedication,
    required this.onOpenAccount,
  });

  final VoidCallback onAddMedication;
  final VoidCallback onOpenAccount;

  void _showFeedback(BuildContext context, DashboardFeedback feedback) {
    final undoDose = feedback.undoDose;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(feedback.message),
        duration: const Duration(seconds: 4),
        // Snack bars with an action stay open by default in current Flutter;
        // a 4-second Undo window is enough here, so let it close itself.
        persist: false,
        action: undoDose == null
            ? null
            : SnackBarAction(
                label: 'Undo',
                onPressed: () =>
                    context.read<DashboardBloc>().add(DoseUndoRequested(undoDose)),
              ),
      ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: BlocConsumer<DashboardBloc, DashboardState>(
          listenWhen: (prev, curr) => curr.feedback != null && prev.feedback != curr.feedback,
          listener: (context, state) => _showFeedback(context, state.feedback!),
          builder: (context, state) {
            final snapshot = state.snapshot;
            final Widget body;
            if (state.status == DashboardStatus.failure) {
              body = MessageView.error(
                key: const ValueKey('error'),
                onRetry: () =>
                    context.read<DashboardBloc>().add(const DashboardRefreshRequested()),
              );
            } else if (state.status == DashboardStatus.loading || snapshot == null) {
              body = const DashboardSkeleton(key: ValueKey('loading'));
            } else {
              body = _DashboardContent(
                key: const ValueKey('ready'),
                state: state,
                snapshot: snapshot,
                onAddMedication: onAddMedication,
                onOpenAccount: onOpenAccount,
              );
            }
            return AnimatedSwitcher(
              duration: context.motion(const Duration(milliseconds: 250)),
              child: body,
            );
          },
        ),
      ),
    );
  }
}

enum _ScheduleFilter {
  all('All'),
  remaining('Remaining'),
  logged('Logged');

  const _ScheduleFilter(this.label);
  final String label;

  bool matches(TodayDose d) => switch (this) {
        all => true,
        remaining => !d.status.isResolved,
        logged => d.status.isResolved,
      };
}

IconData _dayPartIcon(DayPart part) => switch (part) {
      DayPart.morning => Icons.wb_twilight_rounded,
      DayPart.afternoon => Icons.wb_sunny_outlined,
      DayPart.evening => Icons.wb_cloudy_outlined,
      DayPart.night => Icons.nightlight_outlined,
    };

class _DashboardContent extends StatefulWidget {
  const _DashboardContent({
    super.key,
    required this.state,
    required this.snapshot,
    required this.onAddMedication,
    required this.onOpenAccount,
  });

  final DashboardState state;
  final DashboardSnapshot snapshot;
  final VoidCallback onAddMedication;
  final VoidCallback onOpenAccount;

  @override
  State<_DashboardContent> createState() => _DashboardContentState();
}

class _DashboardContentState extends State<_DashboardContent> {
  var _filter = _ScheduleFilter.all;

  Future<void> _refresh(BuildContext context) {
    final bloc = context.read<DashboardBloc>()
      ..add(const DashboardRefreshRequested(userInitiated: true));
    // Keep the pull-to-refresh spinner until the sync finishes.
    return bloc.stream
        .firstWhere((s) => s.sync != SyncIndicator.syncing)
        .timeout(const Duration(seconds: 20), onTimeout: () => bloc.state);
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final snapshot = widget.snapshot;
    final bloc = context.read<DashboardBloc>();
    final next = snapshot.nextDose;
    final isEmpty = snapshot.total == 0;
    final text = Theme.of(context).textTheme;
    final c = context.colors;

    // Two steps on purpose: the tap asks, the dialog confirms. One stray tap
    // while scrolling can no longer tick a dose, or a whole row of them.
    Future<void> take(TodayDose d) async {
      final isLate = d.status == DoseStatus.missed;
      final confirmed = await showConfirmDialog(
        context,
        title: 'Mark as taken?',
        message: '${d.name} · ${DateFormat.Hm().format(d.scheduledAt)}\n${d.detailLabel}',
        confirmLabel: isLate ? 'Mark as taken late' : 'Mark as taken',
        cancelLabel: 'Not yet',
      );
      if (confirmed) bloc.add(DoseStatusChanged(d, DoseStatus.taken));
    }

    // Skipping can be risky, so it needs a warning and a reason, not one tap.
    Future<void> skip(TodayDose d) async {
      final reason = await showSkipReasonSheet(context, d);
      if (reason != null) bloc.add(DoseStatusChanged(d, DoseStatus.skipped, skipReason: reason));
    }

    void undo(TodayDose d) => bloc.add(DoseUndoRequested(d));

    int count(_ScheduleFilter f) => snapshot.doses.where(f.matches).length;
    final sections = [
      for (final s in snapshot.sections)
        if (s.doses.any(_filter.matches))
          (part: s.part, doses: s.doses.where(_filter.matches).toList()),
    ];

    return RefreshIndicator(
      onRefresh: () => _refresh(context),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
                AppSpace.screen, AppSpace.md, AppSpace.screen, 0),
            sliver: SliverList.list(
              children: [
                DaySummary(snapshot: snapshot, onOpenAccount: widget.onOpenAccount),
                SyncStatusLine(
                  sync: state.sync,
                  snapshot: snapshot,
                  onRetry: () => bloc.add(const DashboardRefreshRequested(userInitiated: true)),
                ),
                if (next != null) ...[
                  const SizedBox(height: AppSpace.lg),
                  NextDoseCard(
                    dose: next,
                    now: snapshot.now,
                    busy: state.isBusy(next),
                    onTake: () => take(next),
                    onSkip: () => skip(next),
                  ),
                ],
                const ReminderBanner(),
                const SizedBox(height: AppSpace.xl),
                Text('Upcoming events', style: text.titleLarge),
                const SizedBox(height: AppSpace.md),
                EventsCarousel(events: HealthEvent.samples(snapshot.now)),
                const SizedBox(height: AppSpace.md),
                TipsCard(day: snapshot.now),
                const SizedBox(height: AppSpace.xl),
                Row(
                  children: [
                    Expanded(child: Text('Schedule', style: text.titleLarge)),
                    if (!isEmpty)
                      FilledButton.tonalIcon(
                        onPressed: widget.onAddMedication,
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Add medication'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 40),
                          shape: const StadiumBorder(),
                        ),
                      ),
                  ],
                ),
                if (!isEmpty) ...[
                  const SizedBox(height: AppSpace.md),
                  FilterChipsRow<_ScheduleFilter>(
                    values: _ScheduleFilter.values,
                    selected: _filter,
                    label: (f) => '${f.label} (${count(f)})',
                    onSelected: (f) => setState(() => _filter = f),
                  ),
                ],
              ],
            ),
          ),
          if (isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: AppSpace.xl),
                child: MessageView.empty(onAddMedication: widget.onAddMedication),
              ),
            )
          else if (sections.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.xl),
                child: Column(
                  children: [
                    Icon(Icons.history_rounded, color: c.inkSecondary),
                    const SizedBox(height: AppSpace.sm),
                    Text(
                      _filter == _ScheduleFilter.logged
                          ? 'No doses logged yet'
                          : 'Every dose is logged',
                      style: text.titleSmall,
                    ),
                    TextButton(
                      onPressed: () => setState(() => _filter = _ScheduleFilter.all),
                      child: const Text('Show all doses'),
                    ),
                  ],
                ),
              ),
            )
          else
            for (final section in sections)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.screen),
                sliver: SliverList.list(
                  children: [
                    const SizedBox(height: AppSpace.lg),
                    Row(
                      children: [
                        Icon(_dayPartIcon(section.part), size: 18, color: c.accent),
                        const SizedBox(width: AppSpace.sm),
                        Text(section.part.label, style: text.titleSmall),
                      ],
                    ),
                    const SizedBox(height: AppSpace.sm),
                    for (final dose in section.doses)
                      DoseRow(
                        key: ValueKey(dose.key),
                        dose: dose,
                        busy: state.isBusy(dose),
                        onTake: () => take(dose),
                        onUndo: () => undo(dose),
                      ),
                  ],
                ),
              ),
          // Room at the bottom so the last row clears the gesture bar / snack bar.
          SliverToBoxAdapter(
            child: SizedBox(height: AppSpace.section + MediaQuery.paddingOf(context).bottom),
          ),
        ],
      ),
    );
  }
}
