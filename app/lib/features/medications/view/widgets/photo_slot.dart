import 'package:flutter/material.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/medication_photo.dart';

/// Big tap target at the top of the form. Empty: an invitation to add a
/// photo. Filled: the photo with a "Change" button in its corner.
class PhotoSlot extends StatelessWidget {
  const PhotoSlot({super.key, required this.path, required this.onTap});

  final String? path;
  final VoidCallback? onTap;

  static const _radius = AppRadius.card; // 24
  static const _inset = AppSpace.md; // 12

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final photo = path;

    final c = context.colors;
    if (photo == null) {
      // Compact row: optional, so it shouldn't push the form down.
      return Material(
        color: c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(AppRadius.control)),
          side: c.cardBorder == null ? BorderSide.none : BorderSide(color: c.cardBorder!),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: const BorderRadius.all(Radius.circular(AppRadius.control)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.md, AppSpace.sm, AppSpace.md),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: c.accentSoft, shape: BoxShape.circle),
                  child: Icon(Icons.photo_camera_outlined, size: 20, color: c.accent),
                ),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Add a photo of the bottle', style: text.titleSmall),
                      const SizedBox(height: 2),
                      Text('Optional · helps you recognise it later', style: text.labelMedium),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: c.inkSecondary),
              ],
            ),
          ),
        ),
      );
    }

    return Semantics(
      label: 'Medication photo',
      child: Stack(
        children: [
          MedicationPhoto(source: photo, radius: _radius, height: 200),
          Positioned(
            right: _inset,
            bottom: _inset,
            child: FilledButton.icon(
              onPressed: onTap,
              style: FilledButton.styleFrom(
                backgroundColor: c.surface,
                foregroundColor: c.ink,
                minimumSize: const Size(0, 40),
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
                shape: const StadiumBorder(),
              ),
              icon: const Icon(Icons.photo_camera_rounded, size: 18),
              label: const Text('Change'),
            ),
          ),
        ],
      ),
    );
  }
}
