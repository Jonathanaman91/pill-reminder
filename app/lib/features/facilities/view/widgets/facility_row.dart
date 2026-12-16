import 'package:flutter/material.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../domain/facility.dart';
import 'facility_icons.dart';

/// One place in the list: what it is, how far, and a Directions button.
class FacilityRow extends StatelessWidget {
  const FacilityRow({
    super.key,
    required this.facility,
    required this.onTap,
    required this.onDirections,
  });

  final Facility facility;
  final VoidCallback onTap;
  final VoidCallback onDirections;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = context.colors;
    final f = facility;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.md, AppSpace.xs, AppSpace.xs),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: c.accentSoft,
                    borderRadius: const BorderRadius.all(Radius.circular(AppRadius.cardInner)),
                  ),
                  child: Icon(facilityIcon(f.type), size: 20, color: c.accent),
                ),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(f.name,
                          style: text.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 2),
                      Text(f.kindLabel,
                          style: text.bodyMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: c.inkSecondary),
                const SizedBox(width: AppSpace.sm),
              ],
            ),
            Row(
              children: [
                const SizedBox(width: 52),
                Text(f.distanceLabel, style: text.titleSmall?.tabular),
                if (f.is24Hours) ...[
                  const SizedBox(width: AppSpace.sm),
                  const StatusBadge(label: 'Open 24 hours', icon: Icons.schedule_rounded),
                ],
                const Spacer(),
                TextButton.icon(
                  onPressed: onDirections,
                  icon: const Icon(Icons.directions_rounded, size: 18),
                  label: Text('Directions', semanticsLabel: 'Directions to ${f.name}'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
