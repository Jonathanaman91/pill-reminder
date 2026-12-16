import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/settings/app_settings.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_widgets.dart';

/// Opens Reading settings. Works before login too, from the login screen.
void openReadingSettings(BuildContext context) => Navigator.of(context)
    .push(MaterialPageRoute<void>(builder: (_) => const ReadingSettingsScreen()));

/// "A+ Reading settings" link, shown on the login screens and in Profile.
class ReadingSettingsLink extends StatelessWidget {
  const ReadingSettingsLink({super.key});

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: () => openReadingSettings(context),
      icon: const Icon(Icons.text_increase_rounded, size: 18),
      label: const Text('Reading settings'),
    );
  }
}

/// The Dark mode switch (Appearance). Saved as soon as it changes.
class DarkModeTile extends StatelessWidget {
  const DarkModeTile({super.key});

  @override
  Widget build(BuildContext context) {
    final on = context.select((SettingsCubit c) => c.state.darkMode);
    final c = context.colors;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.xs),
      child: SwitchListTile(
        value: on,
        onChanged: context.read<SettingsCubit>().setDarkMode,
        contentPadding: EdgeInsets.zero,
        secondary: Icon(on ? Icons.dark_mode_outlined : Icons.light_mode_outlined,
            color: c.accent),
        title: Text('Dark mode', style: Theme.of(context).textTheme.titleSmall),
      ),
    );
  }
}

/// Text size, high contrast and reduced motion, with a live preview.
class ReadingSettingsScreen extends StatelessWidget {
  const ReadingSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsCubit>().state;
    final cubit = context.read<SettingsCubit>();
    final text = Theme.of(context).textTheme;
    final c = context.colors;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Reading settings'),
        foregroundColor: Colors.white,
        backgroundColor: Colors.transparent,
        titleTextStyle: text.titleLarge?.copyWith(color: Colors.white),
        flexibleSpace: DecoratedBox(decoration: BoxDecoration(gradient: c.brandGradient)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpace.screen, AppSpace.md, AppSpace.screen, AppSpace.xxl),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Text preview', style: text.titleMedium),
                const SizedBox(height: AppSpace.xs),
                Text('Your daily schedule and reminders will appear at this size.',
                    style: text.bodyLarge),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.xl),
          Text('Text size', style: text.titleMedium),
          const SizedBox(height: AppSpace.xs),
          Text('Standard follows your phone. Larger phone text always takes priority.',
              style: text.bodyMedium),
          const SizedBox(height: AppSpace.md),
          Wrap(
            spacing: AppSpace.sm,
            runSpacing: AppSpace.sm,
            children: [
              for (final o in TextSizeOption.values)
                ChoiceChip(
                  label: Text(o.label),
                  avatar: settings.textSize == o
                      ? Icon(Icons.check_rounded, color: c.onAccent)
                      : null,
                  selected: settings.textSize == o,
                  onSelected: (_) => cubit.setTextSize(o),
                ),
            ],
          ),
          const SizedBox(height: AppSpace.xl),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.xs),
            child: Column(
              children: [
                SwitchListTile(
                  value: settings.highContrast,
                  onChanged: cubit.setHighContrast,
                  contentPadding: EdgeInsets.zero,
                  title: Text('High contrast', style: text.titleSmall),
                  subtitle: const Text('Make text, borders and buttons stand out.'),
                ),
                Divider(height: 1, color: c.divider),
                SwitchListTile(
                  value: settings.reduceMotion,
                  onChanged: cubit.setReduceMotion,
                  contentPadding: EdgeInsets.zero,
                  title: Text('Reduce motion', style: text.titleSmall),
                  subtitle: const Text('Stop automatic slides and reduce transitions.'),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.md),
          Text(
            'Your phone’s accessibility settings stay active even when these switches are off.',
            style: text.bodyMedium,
          ),
          const SizedBox(height: AppSpace.lg),
          OutlinedButton.icon(
            onPressed: settings.hasReadingChanges
                ? () async {
                    await cubit.resetReading();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                            const SnackBar(content: Text('Reading settings are back to normal')));
                    }
                  }
                : null,
            icon: const Icon(Icons.restart_alt_rounded),
            label: const Text('Reset reading settings'),
            style: OutlinedButton.styleFrom(shape: const StadiumBorder()),
          ),
        ],
      ),
    );
  }
}
