import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../../core/settings/app_settings.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../auth/domain/auth_user.dart';
import '../../auth/view/change_password_screen.dart';
import '../../settings/view/reading_settings_screen.dart';
import '../bloc/personal_profile_cubit.dart';
import '../data/personal_profile_remote.dart';
import '../data/profile_repository.dart';
import '../domain/health_profile.dart';
import 'profile_screen.dart';

/// The Profile tab: who you are (display name and photo), how the app
/// looks (dark mode, reading settings) and your health profile.
class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key, required this.user, required this.onOpenAccount});

  final AuthUser user;

  /// Reminders, log out, and (for guests) create an account.
  final VoidCallback onOpenAccount;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => PersonalProfileCubit(
        store: context.read<SettingsStore>(),
        userId: user.id,
        // Guests have no account, so their name and photo stay on this phone.
        remote: user.isGuest ? null : context.read<PersonalProfileRemote?>(),
      ),
      child: _ProfileView(user: user, onOpenAccount: onOpenAccount),
    );
  }
}

class _ProfileView extends StatefulWidget {
  const _ProfileView({required this.user, required this.onOpenAccount});

  final AuthUser user;
  final VoidCallback onOpenAccount;

  @override
  State<_ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<_ProfileView> {
  late Future<HealthProfile> _health = _loadHealth();
  bool _deleting = false;

  Future<void> _changePassword() async {
    final messenger = ScaffoldMessenger.of(context);
    final route = MaterialPageRoute<bool>(builder: (_) => const ChangePasswordScreen());
    final changed = await Navigator.of(context).push(route);
    if (changed != true) return;
    // Wait until the screen has finished sliding away: a message shown while
    // two pages are on screen would appear on both.
    final animation = route.animation;
    if (animation != null && animation.status != AnimationStatus.dismissed) {
      final closed = Completer<void>();
      void onStatus(AnimationStatus status) {
        if (status == AnimationStatus.dismissed && !closed.isCompleted) closed.complete();
      }
      animation.addStatusListener(onStatus);
      await closed.future;
      animation.removeStatusListener(onStatus);
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text(ChangePasswordScreen.changedMessage)));
  }

  Future<HealthProfile> _loadHealth() => context.read<ProfileRepository>().load();

  void _toast(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  // ---------------------------------------------------------------------------
  // Display name
  // ---------------------------------------------------------------------------

  Future<void> _editName(String? current) async {
    final cubit = context.read<PersonalProfileCubit>();
    final result = await showDialog<String>(
      context: context,
      builder: (_) => _NameDialog(current: current),
    );
    if (result == null || !mounted) return;
    if (result.isEmpty && current != null) {
      await cubit.removeDisplayName();
      _toast('Display name removed');
      return;
    }
    final problem = await cubit.setDisplayName(result);
    _toast(problem ?? 'Display name saved');
  }

  // ---------------------------------------------------------------------------
  // Profile photo
  // ---------------------------------------------------------------------------

  Future<void> _choosePhoto(bool hasPhoto) async {
    final cubit = context.read<PersonalProfileCubit>();
    final danger = context.colors.danger;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(sheet, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(sheet, 'gallery'),
            ),
            if (hasPhoto)
              ListTile(
                leading: Icon(Icons.delete_outline_rounded, color: danger),
                title: Text('Remove photo', style: TextStyle(color: danger)),
                onTap: () => Navigator.pop(sheet, 'remove'),
              ),
            const SizedBox(height: AppSpace.sm),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;

    if (choice == 'remove') {
      final confirmed = await showConfirmDialog(
        context,
        title: 'Remove your profile photo?',
        message: 'The photo is deleted from this phone.',
        confirmLabel: 'Remove',
        cancelLabel: 'Keep it',
        style: ConfirmStyle.destructive,
      );
      if (!confirmed) return;
      await cubit.removePhoto();
      _toast('Profile photo removed');
      return;
    }

    try {
      final picked = await ImagePicker().pickImage(
        source: choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );
      if (picked == null) return;
      await cubit.setPhoto(picked.path);
      _toast(hasPhoto ? 'Profile photo changed' : 'Profile photo added');
    } on PlatformException catch (e) {
      _toast(
        e.code.contains('denied')
            ? 'Camera or photo access is turned off. Allow it in Settings → Apps → Pill Reminder.'
            : 'Couldn’t open the ${choice == 'camera' ? 'camera' : 'gallery'}.',
      );
    } catch (_) {
      _toast('Couldn’t save the photo. Please try again.');
    }
  }

  // ---------------------------------------------------------------------------
  // Health profile
  // ---------------------------------------------------------------------------

  Future<void> _editHealth() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ProfileScreen()));
    if (mounted) setState(() => _health = _loadHealth());
  }

  Future<void> _deleteHealth() async {
    final repository = context.read<ProfileRepository>();
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete your health profile?',
      message:
          'Your date of birth, gender, conditions and allergies are removed from this '
          'phone and from your account. Your medications are not affected.',
      confirmLabel: 'Delete',
      cancelLabel: 'Keep it',
      style: ConfirmStyle.destructive,
    );
    if (!confirmed || !mounted) return;
    setState(() => _deleting = true);
    try {
      await repository.save(HealthProfile.empty);
      if (!mounted) return;
      setState(() {
        _deleting = false;
        _health = _loadHealth();
      });
      _toast('Health profile deleted');
    } catch (_) {
      if (!mounted) return;
      setState(() => _deleting = false);
      _toast('Couldn’t delete it on this phone. Please try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final personal = context.watch<PersonalProfileCubit>().state;
    final user = widget.user;
    final shownName = personal.displayName ?? (user.isGuest ? 'Guest' : user.fullName);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        // Pull down to fetch a name or photo changed on another device.
        child: RefreshIndicator(
          onRefresh: context.read<PersonalProfileCubit>().sync,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              AppSpace.screen,
              AppSpace.md,
              AppSpace.screen,
              AppSpace.section + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              GradientHeader(
                padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.md, AppSpace.lg, AppSpace.lg),
                child: Column(
                  children: [
                    Text('My profile', style: text.titleMedium?.copyWith(color: Colors.white)),
                    const SizedBox(height: AppSpace.md),
                    _Avatar(
                      photoPath: personal.photoPath,
                      onTap: () => _choosePhoto(personal.photoPath != null),
                    ),
                    const SizedBox(height: AppSpace.md),
                    Text(
                      shownName,
                      textAlign: TextAlign.center,
                      style: text.headlineMedium?.copyWith(color: Colors.white),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      user.isGuest ? 'No account · saved on this phone only' : user.email,
                      textAlign: TextAlign.center,
                      style: text.labelMedium?.copyWith(color: Colors.white.withValues(alpha: 0.85)),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: AppSpace.xl),
              Text('Appearance', style: text.titleLarge),
              const SizedBox(height: AppSpace.md),
              const DarkModeTile(),
              const Center(child: ReadingSettingsLink()),

              const SizedBox(height: AppSpace.lg),
              Text('Personal profile', style: text.titleLarge),
              const SizedBox(height: AppSpace.xs),
              Text(
                user.isGuest ? 'Kept on this phone only.' : 'Shown on every device you sign in to.',
                style: text.bodyMedium,
              ),
              const SizedBox(height: AppSpace.md),
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
                child: Column(
                  children: [
                    _RowTile(
                      icon: Icons.badge_outlined,
                      title: personal.displayName == null ? 'Add display name' : 'Display name',
                      subtitle: personal.displayName,
                      onTap: () => _editName(personal.displayName),
                    ),
                    _RowTile(
                      icon: Icons.photo_camera_outlined,
                      title: personal.photoPath == null ? 'Add profile photo' : 'Change profile photo',
                      onTap: () => _choosePhoto(personal.photoPath != null),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: AppSpace.xl),
              Text('Health profile', style: text.titleLarge),
              const SizedBox(height: AppSpace.md),
              FutureBuilder<HealthProfile>(
                future: _health,
                builder: (context, snapshot) {
                  final profile = snapshot.data;
                  if (profile == null) {
                    return const Padding(
                      padding: EdgeInsets.all(AppSpace.lg),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  return _HealthCard(
                    profile: profile,
                    deleting: _deleting,
                    onEdit: _editHealth,
                    onDelete: profile.isEmpty ? null : _deleteHealth,
                  );
                },
              ),

              const SizedBox(height: AppSpace.xl),
              Text('Account', style: text.titleLarge),
              const SizedBox(height: AppSpace.md),
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
                child: Column(
                  children: [
                    _RowTile(
                      icon: Icons.manage_accounts_outlined,
                      title: 'Reminders and account',
                      subtitle: user.isGuest
                          ? 'Create an account or delete guest data'
                          : 'Test reminders or log out',
                      onTap: widget.onOpenAccount,
                    ),
                    // A guest has no password to change.
                    if (!user.isGuest)
                      _RowTile(
                        icon: Icons.lock_reset_rounded,
                        title: 'Change password',
                        onTap: _changePassword,
                      ),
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

/// Add / change / remove the display name. Returns the typed name, '' to
/// remove it, or null when cancelled.
class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.current});

  final String? current;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _controller = TextEditingController(text: widget.current ?? '');

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.current;
    return AlertDialog(
      title: Text(current == null ? 'Add display name' : 'Change display name'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 40,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(hintText: 'e.g. Auntie Mei', counterText: ''),
        onSubmitted: (v) => Navigator.pop(context, v),
      ),
      actions: [
        if (current != null)
          TextButton(
            onPressed: () => Navigator.pop(context, ''),
            style: TextButton.styleFrom(foregroundColor: context.colors.danger),
            child: const Text('Remove'),
          ),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(context, _controller.text), child: const Text('Save')),
      ],
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.photoPath, required this.onTap});

  final String? photoPath;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const size = 96.0;
    return Semantics(
      button: true,
      label: photoPath == null ? 'Add profile photo' : 'Change profile photo',
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox.square(
          dimension: size + 8,
          child: Stack(
            children: [
              Container(
                width: size,
                height: size,
                margin: const EdgeInsets.all(4),
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                clipBehavior: Clip.antiAlias,
                child: photoPath == null
                    ? Icon(Icons.person_rounded, size: 56, color: c.gradientStart)
                    : Image.file(
                        File(photoPath!),
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) =>
                            Icon(Icons.person_rounded, size: 56, color: c.gradientStart),
                      ),
              ),
              Positioned(
                right: 2,
                bottom: 2,
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: c.gradientStart,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: const Icon(Icons.photo_camera_rounded, size: 16, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RowTile extends StatelessWidget {
  const _RowTile({required this.icon, required this.title, required this.onTap, this.subtitle});

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListTile(
      onTap: onTap,
      leading: Icon(icon, color: c.accent),
      title: Text(title, style: Theme.of(context).textTheme.titleSmall),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: Icon(Icons.chevron_right_rounded, color: c.inkSecondary),
    );
  }
}

class _HealthCard extends StatelessWidget {
  const _HealthCard({
    required this.profile,
    required this.deleting,
    required this.onEdit,
    required this.onDelete,
  });

  final HealthProfile profile;
  final bool deleting;
  final VoidCallback onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = context.colors;
    final p = profile;

    Widget fact(String label, String value) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: text.labelMedium),
          const SizedBox(height: 2),
          Text(value, style: text.titleSmall?.tabular),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (p.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.lg),
                  child: Text(
                    'Add your date of birth, conditions and allergies, so you can show your '
                    'doctor the full picture.',
                    style: text.bodyMedium,
                  ),
                )
              else ...[
                if (p.dateOfBirth != null)
                  fact(
                    'Date of birth',
                    '${DateFormat('d MMM yyyy').format(p.dateOfBirth!)} · age ${p.ageOn(DateTime.now())}',
                  ),
                if (p.gender != null) fact('Gender', p.gender!.label),
                if (p.conditions.isNotEmpty) fact('Conditions', p.conditions.join(', ')),
                if ((p.allergies ?? '').trim().isNotEmpty) fact('Allergies', p.allergies!.trim()),
              ],
              GradientButton(
                onPressed: deleting ? null : onEdit,
                icon: const Icon(Icons.edit_outlined, size: 18),
                child: Text(p.isEmpty ? 'Add health profile' : 'Edit health profile'),
              ),
            ],
          ),
        ),
        if (onDelete != null)
          Center(
            child: deleting
                ? const Padding(
                    padding: EdgeInsets.all(AppSpace.md),
                    child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                : TextButton.icon(
                    onPressed: onDelete,
                    style: TextButton.styleFrom(foregroundColor: c.danger),
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: const Text('Delete health profile'),
                  ),
          ),
      ],
    );
  }
}
