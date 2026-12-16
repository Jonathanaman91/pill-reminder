import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/form_illustration.dart';
import '../../../core/widgets/medication_photo.dart';
import '../../../core/widgets/message_view.dart';
import '../bloc/medications_cubit.dart';
import '../data/medication_repository.dart';
import '../domain/medication.dart';
import 'add_medication_screen.dart';

/// The Medications tab: every saved medication, including ones that are not
/// scheduled today, each with Edit and Delete.
class MedicationsScreen extends StatelessWidget {
  const MedicationsScreen({super.key, required this.onAddMedication});

  final VoidCallback onAddMedication;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => MedicationsCubit(context.read<MedicationRepository>()),
      child: _MedicationsView(onAddMedication: onAddMedication),
    );
  }
}

class _MedicationsView extends StatefulWidget {
  const _MedicationsView({required this.onAddMedication});

  final VoidCallback onAddMedication;

  @override
  State<_MedicationsView> createState() => _MedicationsViewState();
}

class _MedicationsViewState extends State<_MedicationsView> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _edit(Medication medication) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => AddMedicationScreen(medication: medication),
    ));
  }

  /// Second step before a delete, because it cannot be undone.
  Future<void> _confirmDelete(Medication medication) async {
    final cubit = context.read<MedicationsCubit>();
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete ${medication.name}?',
      message: 'Its reminders stop and it leaves your schedule on every device. '
          'This cannot be undone.',
      confirmLabel: 'Delete',
      cancelLabel: 'Keep it',
      style: ConfirmStyle.destructive,
    );
    if (confirmed) await cubit.delete(medication);
  }

  /// Live search by name, form, or what "Other" means (e.g. "Patch").
  bool _matches(Medication m) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return m.name.toLowerCase().contains(q) ||
        m.form.label.toLowerCase().contains(q) ||
        (m.formDetail ?? '').toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: BlocConsumer<MedicationsCubit, MedicationsState>(
          listenWhen: (prev, curr) => curr.feedback != null && prev.feedback != curr.feedback,
          listener: (context, state) => ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(state.feedback!.message))),
          builder: (context, state) {
            final medications = state.medications;

            if (state.status == MedicationsStatus.loading) {
              return const Center(child: CircularProgressIndicator());
            }
            if (state.status == MedicationsStatus.failure) {
              return MessageView(
                icon: Icons.error_outline_rounded,
                title: 'Couldn’t open your medications',
                body: 'They are still saved on this phone. Please try again.',
                actionLabel: 'Try again',
                actionIcon: Icons.refresh_rounded,
                onAction: context.read<MedicationsCubit>().retry,
              );
            }
            if (medications.isEmpty) {
              return MessageView.empty(onAddMedication: widget.onAddMedication);
            }

            final shown = medications.where(_matches).toList();

            return ListView(
              padding: EdgeInsets.fromLTRB(AppSpace.screen, AppSpace.md, AppSpace.screen,
                  AppSpace.section + MediaQuery.paddingOf(context).bottom),
              children: [
                GradientHeader(
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Medications',
                                style: text.headlineMedium?.copyWith(color: Colors.white)),
                            const SizedBox(height: 2),
                            Text(
                              medications.length == 1
                                  ? '1 medication'
                                  : '${medications.length} medications',
                              style: text.labelMedium?.tabular
                                  .copyWith(color: Colors.white.withValues(alpha: 0.85)),
                            ),
                          ],
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: widget.onAddMedication,
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Add medication'),
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: context.colors.gradientStart,
                          minimumSize: const Size(0, 40),
                          shape: const StadiumBorder(),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpace.md),
                TextField(
                  controller: _search,
                  onChanged: (v) => setState(() => _query = v),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Search by name or form',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            onPressed: () => setState(() {
                              _search.clear();
                              _query = '';
                            }),
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.close_rounded),
                          ),
                  ),
                ),
                const SizedBox(height: AppSpace.sm),
                Text('Tap a medication to edit it', style: text.labelMedium),
                const SizedBox(height: AppSpace.md),
                if (shown.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpace.xl),
                    child: Text(
                      'No medication matches “${_query.trim()}”.',
                      style: text.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                  ),
                for (final medication in shown)
                  _MedicationCard(
                    key: ValueKey(medication.id),
                    medication: medication,
                    deleting: state.deletingIds.contains(medication.id),
                    onEdit: () => _edit(medication),
                    onDelete: () => _confirmDelete(medication),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// One medication: a large photo (or a drawing of its form), its name and
/// form, the dose, and a badge for each reminder time.
class _MedicationCard extends StatelessWidget {
  const _MedicationCard({
    super.key,
    required this.medication,
    required this.deleting,
    required this.onEdit,
    required this.onDelete,
  });

  final Medication medication;
  final bool deleting;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  static const _imageSize = 112.0;

  String get _days {
    final mask = medication.daysMask;
    if (mask == WeekDays.everyDay) return 'Every day';
    return [
      for (var i = 0; i < 7; i++)
        if (WeekDays.has(mask, i)) WeekDays.labels[i],
    ].join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = context.colors;
    final photo = medication.photo;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.md),
      child: AppCard(
        onTap: deleting ? null : onEdit,
        padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.md, AppSpace.xs, AppSpace.md),
        child: AnimatedOpacity(
          duration: context.motion(const Duration(milliseconds: 200)),
          opacity: deleting ? 0.5 : 1,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (photo != null)
                    MedicationPhoto(source: photo, radius: AppRadius.cardInner, size: _imageSize)
                  else
                    Container(
                      width: _imageSize,
                      height: _imageSize,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: c.accentSoft,
                        borderRadius:
                            const BorderRadius.all(Radius.circular(AppRadius.cardInner)),
                      ),
                      child: FormIllustration(form: medication.form, size: 72),
                    ),
                  const SizedBox(width: AppSpace.md),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: AppSpace.sm),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(medication.name, style: text.titleMedium),
                          const SizedBox(height: 2),
                          Text(
                            medication.form == DosageForm.other &&
                                    (medication.formDetail ?? '').trim().isNotEmpty
                                ? medication.formDetail!.trim()
                                : medication.form.label,
                            style: text.labelMedium?.copyWith(color: c.accent),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (deleting)
                    const SizedBox.square(
                      dimension: 48,
                      child: Center(
                        child: SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    )
                  else
                    PopupMenuButton<_RowAction>(
                      tooltip: 'Edit or delete ${medication.name}',
                      icon: Icon(Icons.more_vert_rounded, color: c.inkSecondary),
                      onSelected: (action) => switch (action) {
                        _RowAction.edit => onEdit(),
                        _RowAction.delete => onDelete(),
                      },
                      itemBuilder: (context) => [
                        const PopupMenuItem(
                          value: _RowAction.edit,
                          child: ListTile(
                            leading: Icon(Icons.edit_outlined),
                            title: Text('Edit'),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                        PopupMenuItem(
                          value: _RowAction.delete,
                          child: ListTile(
                            leading: Icon(Icons.delete_outline_rounded, color: c.danger),
                            title: Text('Delete', style: TextStyle(color: c.danger)),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              const SizedBox(height: AppSpace.md),
              Padding(
                padding: const EdgeInsets.only(right: AppSpace.sm),
                child: Text(medication.detailLabel, style: text.bodyMedium?.tabular.copyWith(color: c.ink)),
              ),
              const SizedBox(height: AppSpace.sm),
              Padding(
                padding: const EdgeInsets.only(right: AppSpace.sm),
                child: Wrap(
                  spacing: AppSpace.sm,
                  runSpacing: AppSpace.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final t in medication.times)
                      StatusBadge(label: t.hhmm, icon: Icons.alarm_rounded),
                    Text(_days, style: text.labelMedium?.tabular),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _RowAction { edit, delete }
