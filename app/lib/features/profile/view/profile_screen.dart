import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../../core/widgets/submit_button.dart';
import '../bloc/profile_cubit.dart';
import '../data/profile_repository.dart';
import '../domain/health_profile.dart';

/// Health profile: date of birth, gender, long-term conditions and allergies.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => ProfileCubit(context.read<ProfileRepository>()),
      child: const _ProfileForm(),
    );
  }
}

class _ProfileForm extends StatefulWidget {
  const _ProfileForm();

  @override
  State<_ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<_ProfileForm> {
  final _newCondition = TextEditingController();
  final _allergies = TextEditingController();
  bool _filled = false;

  ProfileCubit get _cubit => context.read<ProfileCubit>();

  @override
  void dispose() {
    _newCondition.dispose();
    _allergies.dispose();
    super.dispose();
  }

  void _toast(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  Future<void> _pickBirthday(DateTime? current) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: current ?? DateTime(now.year - 40),
      firstDate: DateTime(1900),
      lastDate: now,
      initialEntryMode: DatePickerEntryMode.calendarOnly,
      initialDatePickerMode: DatePickerMode.year, // pick the year first
      helpText: 'Date of birth',
    );
    if (picked != null) _cubit.setDateOfBirth(picked);
  }

  void _addCondition() {
    final problem = _cubit.addCondition(_newCondition.text);
    if (problem != null) {
      _toast(problem);
    } else {
      _newCondition.clear();
    }
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_cubit.state.changed) {
      Navigator.of(context).pop();
      return;
    }
    if (await _cubit.save() && mounted) {
      _toast('Health profile saved');
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<ProfileCubit>().state;
    final text = Theme.of(context).textTheme;
    final p = state.profile;

    if (state.status == ProfileStatus.loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!_filled) {
      _allergies.text = p.allergies ?? '';
      _filled = true;
    }

    final age = p.ageOn(DateTime.now());
    // Quick choices first, then anything the user typed themselves.
    final custom = p.conditions.where(
      (c) => !HealthProfile.commonConditions.any((x) => x.toLowerCase() == c.toLowerCase()),
    );

    return Scaffold(
      appBar: GradientAppBar(title: const Text('Health profile')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpace.screen, AppSpace.sm, AppSpace.screen, AppSpace.xxl),
        children: [
          Text(
            'Kept on this phone and in your account. It helps you show your doctor the full '
            'picture. Admins only ever see totals, never your details.',
            style: text.bodyMedium,
          ),

          _Section(
            label: 'Date of birth',
            child: InkWell(
              onTap: () => _pickBirthday(p.dateOfBirth),
              borderRadius: const BorderRadius.all(Radius.circular(AppRadius.control)),
              child: InputDecorator(
                isEmpty: false,
                decoration: InputDecoration(
                  suffixIcon: p.dateOfBirth == null
                      ? const Icon(Icons.calendar_today_rounded, size: 18)
                      : IconButton(
                          onPressed: () => _cubit.setDateOfBirth(null),
                          tooltip: 'Remove date of birth',
                          icon: const Icon(Icons.close_rounded, size: 18),
                        ),
                ),
                child: Text(
                  p.dateOfBirth == null
                      ? 'Not set'
                      : '${DateFormat('d MMMM yyyy').format(p.dateOfBirth!)} · age $age',
                  style: (p.dateOfBirth == null ? text.bodyMedium : text.bodyLarge)?.tabular,
                ),
              ),
            ),
          ),

          _Section(
            label: 'Gender',
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final g in Gender.values) ...[
                    if (g != Gender.values.first) const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: _ChoiceTile(
                        icon: genderIcon(g),
                        label: g.label,
                        selected: p.gender == g,
                        // Tapping the chosen one again clears it.
                        onTap: () => _cubit.setGender(p.gender == g ? null : g),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          _Section(
            label: 'Long-term conditions',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: AppSpace.sm,
                  runSpacing: AppSpace.sm,
                  children: [
                    for (final c in HealthProfile.commonConditions)
                      FilterChip(
                        avatar: Icon(
                          conditionIcon(c),
                          size: 18,
                          color: p.conditions.any((x) => x.toLowerCase() == c.toLowerCase())
                              ? context.colors.onAccent
                              : context.colors.accent,
                        ),
                        label: Text(c),
                        selected: p.conditions.any((x) => x.toLowerCase() == c.toLowerCase()),
                        onSelected: (_) => _cubit.toggleCondition(c),
                        showCheckmark: false,
                      ),
                    for (final c in custom)
                      InputChip(
                        avatar: Icon(conditionIcon(c), size: 18, color: context.colors.onAccent),
                        label: Text(c),
                        selected: true,
                        showCheckmark: false,
                        onDeleted: () => _cubit.toggleCondition(c),
                        deleteIcon: const Icon(Icons.close_rounded, size: 18),
                        deleteButtonTooltipMessage: 'Remove $c',
                      ),
                  ],
                ),
                const SizedBox(height: AppSpace.md),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _newCondition,
                        textCapitalization: TextCapitalization.sentences,
                        maxLength: 60,
                        onSubmitted: (_) => _addCondition(),
                        decoration: const InputDecoration(hintText: 'Another condition', counterText: ''),
                      ),
                    ),
                    const SizedBox(width: AppSpace.sm),
                    IconButton.filledTonal(
                      onPressed: _addCondition,
                      tooltip: 'Add condition',
                      icon: const Icon(Icons.add_rounded),
                    ),
                  ],
                ),
              ],
            ),
          ),

          _Section(
            label: 'Allergies (optional)',
            child: TextField(
              controller: _allergies,
              textCapitalization: TextCapitalization.sentences,
              maxLength: 255,
              minLines: 1,
              maxLines: 3,
              onChanged: _cubit.setAllergies,
              decoration: const InputDecoration(hintText: 'e.g. Penicillin, peanuts', counterText: ''),
            ),
          ),

          if (state.error != null) ...[
            const SizedBox(height: AppSpace.lg),
            Text(state.error!, style: text.bodyMedium?.copyWith(color: context.colors.danger)),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.screen, AppSpace.sm, AppSpace.screen, AppSpace.md),
          child: SubmitButton(
            label: 'Save profile',
            submitting: state.status == ProfileStatus.saving,
            onPressed: _save,
          ),
        ),
      ),
    );
  }
}

/// A picture for each quick-choice condition, so the list is easy to scan.
/// Conditions the user typed themselves get a general medical icon.
IconData conditionIcon(String condition) {
  switch (condition.toLowerCase()) {
    case 'diabetes':
      return Icons.bloodtype_rounded; // blood sugar
    case 'high blood pressure':
      return Icons.monitor_heart_rounded;
    case 'high cholesterol':
      return Icons.fastfood_rounded;
    case 'heart disease':
      return Icons.favorite_rounded;
    case 'asthma':
      return Icons.air_rounded;
    case 'kidney disease':
      return Icons.water_drop_rounded;
    case 'thyroid problem':
      return Icons.speed_rounded; // metabolism
    case 'arthritis':
      return Icons.accessibility_new_rounded;
    case 'depression or anxiety':
      return Icons.psychology_rounded;
    case 'epilepsy':
      return Icons.bolt_rounded;
    default:
      return Icons.medical_information_rounded;
  }
}

IconData genderIcon(Gender gender) => switch (gender) {
  Gender.female => Icons.female_rounded,
  Gender.male => Icons.male_rounded,
  Gender.unspecified => Icons.visibility_off_rounded,
};

/// A selectable card with a large icon above its label (used for gender).
class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({required this.icon, required this.label, required this.selected, required this.onTap});

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? c.accent : c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(AppRadius.cardInner)),
          side: BorderSide(color: selected ? c.accent : c.divider, width: 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.md, horizontal: AppSpace.xs),
            child: Column(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? Colors.white.withValues(alpha: 0.2) : c.accentSoft,
                  ),
                  child: Icon(icon, size: 26, color: selected ? c.onAccent : c.accent),
                ),
                const SizedBox(height: AppSpace.sm),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: Theme.of(
                    context,
                  ).textTheme.labelLarge?.copyWith(color: selected ? c.onAccent : c.ink),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelMedium),
          const SizedBox(height: AppSpace.sm),
          child,
        ],
      ),
    );
  }
}
