import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_tokens.dart';

/// A white rounded card on the tinted background. In high contrast mode it
/// gets a visible edge too.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppRadius.cardPadding),
    this.onTap,
    this.selected = false,
    this.color,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  /// Draws an accent outline, e.g. the chosen 7-day or 30-day summary.
  final bool selected;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final side = selected
        ? BorderSide(color: c.accent, width: 2)
        : c.cardBorder != null
        ? BorderSide(color: c.cardBorder!, width: 1.5)
        : BorderSide.none;
    const radius = BorderRadius.all(Radius.circular(AppRadius.card));
    return Material(
      color: color ?? c.surface,
      shape: RoundedRectangleBorder(borderRadius: radius, side: side),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// The green gradient primary button. Still a [FilledButton] underneath, so
/// it keeps the theme's size, focus and disabled behaviour.
class GradientButton extends StatelessWidget {
  const GradientButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.icon,
    this.height = 48,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final Widget? icon;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final enabled = onPressed != null;
    final style = FilledButton.styleFrom(
      backgroundColor: Colors.transparent,
      disabledBackgroundColor: Colors.transparent,
      foregroundColor: Colors.white,
      disabledForegroundColor: c.inkSecondary,
      shadowColor: Colors.transparent,
      minimumSize: Size(0, height),
      shape: const StadiumBorder(),
    );
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: const StadiumBorder(),
        gradient: enabled ? c.brandGradient : null,
        color: enabled ? null : c.surfaceMuted,
      ),
      child: icon == null
          ? FilledButton(onPressed: onPressed, style: style, child: child)
          : FilledButton.icon(onPressed: onPressed, style: style, icon: icon, label: child),
    );
  }
}

/// The small rounded "pill" that says what state a dose is in.
class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.label, required this.icon, this.tone = BadgeTone.accent});

  final String label;
  final IconData icon;
  final BadgeTone tone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (Color bg, Color fg) = switch (tone) {
      BadgeTone.accent => (c.accentSoft, c.accent),
      BadgeTone.danger => (c.dangerSoft, c.danger),
      BadgeTone.neutral => (c.surfaceMuted, c.inkSecondary),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.full)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: AppSpace.xs),
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.labelMedium?.tabular.copyWith(color: fg, fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

enum BadgeTone { accent, danger, neutral }

/// A section heading with its icon, e.g. "⏰ Reminder times".
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.label, {super.key, required this.icon, this.trailing});

  final String label;
  final IconData icon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      children: [
        Icon(icon, size: 18, color: c.accent),
        const SizedBox(width: AppSpace.sm),
        Expanded(child: Text(label, style: Theme.of(context).textTheme.titleSmall)),
        ?trailing,
      ],
    );
  }
}

/// The large gradient header card at the top of a tab ("History",
/// "Nearby care", "My profile"), with white text.
class GradientHeader extends StatelessWidget {
  const GradientHeader({super.key, required this.child, this.padding = const EdgeInsets.all(AppSpace.lg)});

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        gradient: context.colors.heroGradient,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.card)),
      ),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Colors.white),
        child: IconTheme.merge(
          data: const IconThemeData(color: Colors.white),
          child: child,
        ),
      ),
    );
  }
}

/// A row of filter chips with counts, e.g. "All (5) · Remaining (5)".
class FilterChipsRow<T> extends StatelessWidget {
  const FilterChipsRow({
    super.key,
    required this.values,
    required this.selected,
    required this.label,
    required this.onSelected,
  });

  final List<T> values;
  final T selected;
  final String Function(T value) label;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpace.sm,
      runSpacing: AppSpace.sm,
      children: [
        for (final v in values)
          ChoiceChip(
            label: Text(label(v)),
            labelStyle: Theme.of(context).chipTheme.labelStyle?.tabular,
            selected: v == selected,
            onSelected: (_) => onSelected(v),
            visualDensity: VisualDensity.compact,
          ),
      ],
    );
  }
}

/// The green gradient app bar of a form screen ("Add medication", "Health
/// profile", "Reading settings"). The gradient is painted behind the whole
/// bar, status bar included, so the white title is always readable.
class GradientAppBar extends StatelessWidget implements PreferredSizeWidget {
  const GradientAppBar({super.key, required this.title, this.actions});

  final Widget title;
  final List<Widget>? actions;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(gradient: context.colors.brandGradient),
      child: AppBar(
        title: title,
        actions: actions,
        foregroundColor: Colors.white,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        titleTextStyle: Theme.of(context).textTheme.titleLarge?.copyWith(color: Colors.white),
      ),
    );
  }
}
