import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/validation/validators.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/form_illustration.dart';
import '../../../core/widgets/submit_button.dart';
import '../bloc/add_medication_cubit.dart';
import '../data/medication_repository.dart';
import '../domain/medication.dart';
import 'widgets/photo_slot.dart';
import 'widgets/time_wheel_sheet.dart';

/// The medication form. With no [medication] it adds a new one; with a saved
/// [medication] it opens filled in, and Save asks before changing it.
class AddMedicationScreen extends StatelessWidget {
  const AddMedicationScreen({super.key, this.medication});

  final Medication? medication;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) =>
          AddMedicationCubit(context.read<MedicationRepository>(), editing: medication),
      child: _AddMedicationForm(medication),
    );
  }
}

class _AddMedicationForm extends StatefulWidget {
  const _AddMedicationForm(this.medication);

  /// The saved medication being edited, or null when adding.
  final Medication? medication;

  @override
  State<_AddMedicationForm> createState() => _AddMedicationFormState();
}

class _AddMedicationFormState extends State<_AddMedicationForm> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _strength = TextEditingController();
  final _instructions = TextEditingController();
  final _formDetail = TextEditingController(); // "Other" form, e.g. Patch
  final _picker = ImagePicker();
  bool _saved = false;

  static const _instructionPresets = ['Before food', 'After food', 'With food', 'Before bed'];

  AddMedicationCubit get _cubit => context.read<AddMedicationCubit>();
  Medication? get _editing => widget.medication;

  @override
  void initState() {
    super.initState();
    final m = _editing;
    if (m != null) {
      _name.text = m.name;
      _strength.text = Medication.trimNumber(m.dosageAmount);
      _instructions.text = m.instructions ?? '';
      _formDetail.text = m.formDetail ?? '';
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _strength.dispose();
    _instructions.dispose();
    _formDetail.dispose();
    super.dispose();
  }

  /// Is there anything the user would lose by leaving now?
  bool get _hasInput {
    final m = _editing;
    if (m != null) {
      return _cubit.choicesChanged ||
          _name.text.trim() != m.name ||
          Validators.parseAmount(_strength.text) != m.dosageAmount ||
          _instructions.text.trim() != (m.instructions ?? '') ||
          _formDetail.text.trim() != (m.formDetail ?? '');
    }
    final s = _cubit.state;
    return _name.text.isNotEmpty ||
        _strength.text.isNotEmpty ||
        _instructions.text.isNotEmpty ||
        s.photoPath != null ||
        s.times.isNotEmpty;
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  // ---------------------------------------------------------------------------
  // Photo
  // ---------------------------------------------------------------------------

  Future<void> _choosePhoto() async {
    // While editing, the saved photo can be replaced but not removed, so
    // "remove" only undoes a photo picked in this visit.
    final savedPhoto = _editing?.photo;
    final current = _cubit.state.photoPath;
    final canRemove = current != null && current != savedPhoto;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_rounded),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(sheet, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(sheet, 'gallery'),
            ),
            if (canRemove)
              ListTile(
                leading: Icon(Icons.delete_outline_rounded, color: context.colors.danger),
                title: Text(savedPhoto == null ? 'Remove photo' : 'Go back to the saved photo',
                    style: TextStyle(color: context.colors.danger)),
                onTap: () => Navigator.pop(sheet, 'remove'),
              ),
            const SizedBox(height: AppSpace.sm),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'remove') {
      _cubit.setPhoto(savedPhoto);
      return;
    }

    try {
      final picked = await _picker.pickImage(
        source: choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
        // Shrinks a 12 MP photo (~4 MB) to roughly 200 KB — quicker to upload
        // on a weak connection, and well under the server's 5 MB limit.
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 80,
      );
      if (picked != null) _cubit.setPhoto(picked.path);
    } on PlatformException catch (e) {
      _toast(e.code.contains('denied')
          ? 'Camera or photo access is turned off. Allow it in Settings → Apps → Pill Reminder.'
          : 'Couldn’t open the ${choice == 'camera' ? 'camera' : 'gallery'}.');
    }
  }

  // ---------------------------------------------------------------------------
  // Times and dates
  // ---------------------------------------------------------------------------

  /// Hour and minute wheels, like the phone's alarm clock.
  Future<ClockTime?> _pickTime(ClockTime initial, {required String confirmLabel}) {
    final s = _cubit.state;
    return showTimeWheelSheet(
      context,
      initial: initial,
      daysMask: s.daysMask,
      startDate: s.startDate,
      confirmLabel: confirmLabel,
    );
  }

  Future<void> _addTime() async {
    final last = _cubit.state.times.isEmpty ? null : _cubit.state.times.last;
    // Suggest 08:00 first, then 4 hours after the latest time.
    final suggestion =
        last == null ? const ClockTime(8, 0) : ClockTime((last.hour + 4) % 24, last.minute);
    final picked = await _pickTime(suggestion, confirmLabel: 'Add');
    if (picked == null) return;
    final problem = _cubit.addTime(picked);
    if (problem != null) _toast(problem);
  }

  /// Tapping a time chip opens the wheels to change it.
  Future<void> _changeTime(ClockTime current) async {
    final picked = await _pickTime(current, confirmLabel: 'Change');
    if (picked == null) return;
    final problem = _cubit.replaceTime(current, picked);
    if (problem != null) _toast(problem);
  }

  Future<DateTime?> _pickDate(DateTime initial, {DateTime? first}) {
    final now = DateTime.now();
    return showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first ?? DateTime(now.year - 1),
      lastDate: DateTime(now.year + 3),
    );
  }

  // ---------------------------------------------------------------------------
  // Save
  // ---------------------------------------------------------------------------

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    _cubit.revealErrors();
    final textOk = _formKey.currentState!.validate();
    if (!textOk || !_cubit.state.choicesValid) {
      _toast('Some details are missing. Check the fields marked in red.');
      return;
    }

    final editing = _editing;
    if (editing != null) {
      if (!_hasInput) {
        _saved = true;
        _toast('Nothing was changed.');
        Navigator.of(context).pop();
        return;
      }
      // Second step: changing a medication changes its reminders too, so ask.
      final confirmed = await showConfirmDialog(
        context,
        title: 'Save changes?',
        message: '${editing.name} and its reminders will follow the new details from now on.',
        confirmLabel: 'Save changes',
        cancelLabel: 'Keep editing',
      );
      if (!confirmed || !mounted) return;
    }

    final ok = await _cubit.save(
      name: _name.text,
      strength: Validators.parseAmount(_strength.text)!,
      instructions: _instructions.text,
      formDetail: _formDetail.text,
    );
    if (!ok || !mounted) return;

    final name = _name.text.trim();
    final count = _cubit.state.times.length;
    _saved = true;
    _toast(editing != null
        ? '$name updated'
        : '$name added · $count reminder${count == 1 ? '' : 's'} a day');
    Navigator.of(context).pop();
  }

  Future<void> _confirmDiscard() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(_editing == null ? 'Discard this medication?' : 'Discard your changes?'),
        content: Text(_editing == null
            ? 'What you’ve entered will be lost.'
            : '${_editing!.name} will stay as it was.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Keep editing'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            style: TextButton.styleFrom(foregroundColor: context.colors.danger),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (discard == true && mounted) Navigator.of(context).pop();
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AddMedicationCubit>().state;
    final text = Theme.of(context).textTheme;
    final autovalidate =
        state.showErrors ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled;

    return PopScope(
      // Back is intercepted so a half-filled form isn't lost by accident.
      // (Navigator.pop() in _save/_confirmDiscard still closes the screen.)
      canPop: _saved,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_hasInput) {
          _confirmDiscard();
        } else {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_editing == null ? 'Add medication' : 'Edit medication'),
          foregroundColor: Colors.white,
          backgroundColor: Colors.transparent,
          titleTextStyle: text.titleLarge?.copyWith(color: Colors.white),
          flexibleSpace: DecoratedBox(
            decoration: BoxDecoration(gradient: context.colors.brandGradient),
          ),
        ),
        body: Form(
          key: _formKey,
          autovalidateMode: autovalidate,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
                AppSpace.screen, AppSpace.sm, AppSpace.screen, AppSpace.xxl),
            children: [
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                validator: Validators.medicationName,
                decoration: const InputDecoration(
                  labelText: 'Medication name',
                  hintText: 'e.g. Metformin',
                  prefixIcon: Icon(Icons.medication_outlined),
                ),
              ),
              const SizedBox(height: AppSpace.md),
              PhotoSlot(path: state.photoPath, onTap: state.submitting ? null : _choosePhoto),

              _Section(
                label: 'Form',
                icon: Icons.category_outlined,
                child: _FormGrid(
                  selected: state.form,
                  onSelected: _cubit.setForm,
                ),
              ),

              // "Other" means something different for every medicine, so ask what.
              AnimatedSize(
                duration: const Duration(milliseconds: 200),
                alignment: Alignment.topCenter,
                child: state.form != DosageForm.other
                    ? const SizedBox(width: double.infinity)
                    : Padding(
                        padding: const EdgeInsets.only(top: AppSpace.md),
                        child: TextFormField(
                          controller: _formDetail,
                          autofocus: _editing == null,
                          textCapitalization: TextCapitalization.sentences,
                          textInputAction: TextInputAction.next,
                          maxLength: 40,
                          validator: Validators.formDetail,
                          decoration: const InputDecoration(
                            labelText: 'What form is it?',
                            hintText: 'e.g. Patch, Powder, Nasal spray',
                            counterText: '',
                          ),
                        ),
                      ),
              ),

              _Section(
                label: 'Strength',
                icon: Icons.science_outlined,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _strength,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                        textInputAction: TextInputAction.next,
                        validator: Validators.strength,
                        style: text.bodyLarge?.tabular,
                        decoration: const InputDecoration(labelText: 'Amount', hintText: '500'),
                      ),
                    ),
                    const SizedBox(width: AppSpace.md),
                    SizedBox(
                      width: 116,
                      child: DropdownButtonFormField<String>(
                        // Rebuild when the form changes so the list of units updates.
                        key: ValueKey(state.form),
                        initialValue: state.unit,
                        decoration: const InputDecoration(labelText: 'Unit'),
                        items: [
                          // A unit saved earlier (or on another device) stays
                          // selectable even if this form doesn't list it.
                          for (final u in {...state.form.units, state.unit})
                            DropdownMenuItem(value: u, child: Text(u)),
                        ],
                        onChanged: (u) {
                          if (u != null) _cubit.setUnit(u);
                        },
                      ),
                    ),
                  ],
                ),
              ),

              if (state.form.countable)
                _Section(
                  label: 'Each dose',
                  icon: Icons.medication_liquid_outlined,
                  child: _QuantityStepper(
                    quantity: state.quantity,
                    noun: state.form.name,
                    onChange: _cubit.changeQuantity,
                  ),
                ),

              _Section(
                label: 'Reminder times',
                icon: Icons.alarm_rounded,
                error: state.showErrors ? state.timesError : null,
                child: Wrap(
                  spacing: AppSpace.sm,
                  runSpacing: AppSpace.sm,
                  children: [
                    for (final t in state.times)
                      InputChip(
                        label: Text(t.hhmm, style: text.titleSmall?.tabular),
                        onPressed: () => _changeTime(t),
                        tooltip: 'Change ${t.hhmm}',
                        onDeleted: () => _cubit.removeTime(t),
                        deleteIcon: const Icon(Icons.close_rounded, size: 18),
                        deleteButtonTooltipMessage: 'Remove ${t.hhmm}',
                      ),
                    ActionChip(
                      avatar: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Add time'),
                      onPressed: _addTime,
                    ),
                  ],
                ),
              ),

              _Section(
                label: 'Repeat',
                icon: Icons.repeat_rounded,
                error: state.showErrors ? state.daysError : null,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(value: true, label: Text('Every day')),
                        ButtonSegment(value: false, label: Text('Choose days')),
                      ],
                      selected: {state.everyDay},
                      onSelectionChanged: (s) => _cubit.setEveryDay(s.first),
                      showSelectedIcon: false,
                    ),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 200),
                      alignment: Alignment.topCenter,
                      child: state.everyDay
                          ? const SizedBox(width: double.infinity)
                          : Padding(
                              padding: const EdgeInsets.only(top: AppSpace.md),
                              child: Wrap(
                                spacing: AppSpace.sm,
                                runSpacing: AppSpace.sm,
                                children: [
                                  for (var i = 0; i < 7; i++)
                                    FilterChip(
                                      label: Text(WeekDays.labels[i]),
                                      selected: WeekDays.has(state.customDays, i),
                                      onSelected: (_) => _cubit.toggleDay(i),
                                      showCheckmark: false,
                                    ),
                                ],
                              ),
                            ),
                    ),
                  ],
                ),
              ),

              _Section(
                label: 'Dates',
                icon: Icons.calendar_month_outlined,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _DateField(
                        label: 'Start',
                        value: state.startDate,
                        onTap: () async {
                          final d = await _pickDate(state.startDate);
                          if (d != null) _cubit.setStartDate(d);
                        },
                      ),
                    ),
                    const SizedBox(width: AppSpace.md),
                    Expanded(
                      child: _DateField(
                        label: 'End',
                        value: state.endDate,
                        emptyText: 'No end date',
                        error: state.endDateError,
                        onClear: state.endDate == null ? null : () => _cubit.setEndDate(null),
                        onTap: () async {
                          final d = await _pickDate(state.endDate ?? state.startDate,
                              first: state.startDate);
                          if (d != null) _cubit.setEndDate(d);
                        },
                      ),
                    ),
                  ],
                ),
              ),

              _Section(
                label: 'Instructions (optional)',
                icon: Icons.notes_rounded,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _instructions,
                      textCapitalization: TextCapitalization.sentences,
                      maxLength: 255,
                      validator: Validators.instructions,
                      decoration: const InputDecoration(
                        hintText: 'e.g. After food',
                        counterText: '',
                      ),
                    ),
                    const SizedBox(height: AppSpace.sm),
                    Wrap(
                      spacing: AppSpace.sm,
                      runSpacing: AppSpace.sm,
                      children: [
                        for (final preset in _instructionPresets)
                          ActionChip(
                            label: Text(preset),
                            onPressed: () => _instructions.text = preset,
                              ),
                      ],
                    ),
                  ],
                ),
              ),

              if (state.saveError != null) ...[
                const SizedBox(height: AppSpace.lg),
                Text(state.saveError!,
                    style: text.bodyMedium?.copyWith(color: context.colors.danger)),
              ],
            ],
          ),
        ),
        // The one accent button, pinned so it's always reachable.
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpace.screen, AppSpace.sm, AppSpace.screen, AppSpace.md),
            child: SubmitButton(
              label: _editing == null ? 'Save medication' : 'Save changes',
              submitting: state.submitting,
              onPressed: _save,
            ),
          ),
        ),
      ),
    );
  }
}

/// A labelled group of fields, with an optional error under it.
class _Section extends StatelessWidget {
  const _Section({required this.label, required this.icon, required this.child, this.error});

  final String label;
  final IconData icon;
  final Widget child;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionLabel(label, icon: icon),
          const SizedBox(height: AppSpace.sm),
          child,
          if (error != null) ...[
            const SizedBox(height: AppSpace.sm),
            Text(error!, style: text.bodyMedium?.copyWith(color: context.colors.danger)),
          ],
        ],
      ),
    );
  }
}

/// The eight dosage forms as illustrated buttons, four to a row. The
/// chosen one gets an accent outline and a check mark.
class _FormGrid extends StatelessWidget {
  const _FormGrid({required this.selected, required this.onSelected});

  final DosageForm selected;
  final ValueChanged<DosageForm> onSelected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    return GridView.count(
      crossAxisCount: 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: AppSpace.sm,
      crossAxisSpacing: AppSpace.sm,
      childAspectRatio: 0.82,
      children: [
        for (final f in DosageForm.values)
          Semantics(
            button: true,
            selected: f == selected,
            child: Material(
              color: f == selected ? c.accentSoft : c.surface,
              shape: RoundedRectangleBorder(
                borderRadius: const BorderRadius.all(Radius.circular(AppRadius.cardInner)),
                side: BorderSide(
                  color: f == selected ? c.accent : (c.cardBorder ?? c.divider),
                  width: f == selected ? 2 : 1,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onSelected(f),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          FormIllustration(form: f, size: 36),
                          const SizedBox(height: AppSpace.xs),
                          Text(
                            f.label,
                            style: text.labelMedium?.copyWith(
                              color: f == selected ? c.accent : c.ink,
                              fontWeight: f == selected ? FontWeight.w700 : FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    if (f == selected)
                      Positioned(
                        top: 4,
                        right: 4,
                        child: Icon(Icons.check_circle_rounded, size: 18, color: c.accent),
                      ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _QuantityStepper extends StatelessWidget {
  const _QuantityStepper({required this.quantity, required this.noun, required this.onChange});

  final double quantity;
  final String noun; // tablet / capsule
  final ValueChanged<double> onChange;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final whole = quantity == quantity.roundToDouble();
    final number = whole ? quantity.toInt().toString() : quantity.toString();
    final label = '$number ${quantity == 1 ? noun : '${noun}s'}';

    return Row(
      children: [
        IconButton.filledTonal(
          onPressed: quantity > AddMedicationCubit.minQuantity ? () => onChange(-0.5) : null,
          tooltip: 'Half less',
          icon: const Icon(Icons.remove_rounded),
        ),
        SizedBox(
          width: 120,
          child: Text(label, textAlign: TextAlign.center, style: text.titleMedium?.tabular),
        ),
        IconButton.filledTonal(
          onPressed: quantity < AddMedicationCubit.maxQuantity ? () => onChange(0.5) : null,
          tooltip: 'Half more',
          icon: const Icon(Icons.add_rounded),
        ),
      ],
    );
  }
}

/// Looks like a text box, opens a date picker when tapped.
class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.value,
    required this.onTap,
    this.emptyText = '',
    this.error,
    this.onClear,
  });

  final String label;
  final DateTime? value;
  final VoidCallback onTap;
  final String emptyText;
  final String? error;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      borderRadius: const BorderRadius.all(Radius.circular(AppRadius.control)),
      child: InputDecorator(
        isEmpty: false,
        decoration: InputDecoration(
          labelText: label,
          errorText: error,
          suffixIcon: onClear == null
              ? const Icon(Icons.calendar_today_rounded, size: 18)
              : IconButton(
                  onPressed: onClear,
                  tooltip: 'Remove end date',
                  icon: const Icon(Icons.close_rounded, size: 18),
                ),
        ),
        child: Text(
          value == null ? emptyText : DateFormat('d MMM yyyy').format(value!),
          style: (value == null ? text.bodyMedium : text.bodyLarge)?.tabular,
        ),
      ),
    );
  }
}
