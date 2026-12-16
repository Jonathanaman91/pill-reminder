import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../features/medications/domain/medication.dart';
import '../theme/app_tokens.dart';

/// A small flat drawing of each dosage form (tablet, capsule, bottle…),
/// drawn in the logo's green with amber details. Used on the Add medication form
/// buttons and in place of a photo on the Medications tab.
class FormIllustration extends StatelessWidget {
  const FormIllustration({super.key, required this.form, this.size = 40});

  final DosageForm form;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      label: form.label,
      child: CustomPaint(
        size: Size.square(size),
        painter: _FormPainter(
          form: form,
          primary: c.gradientStart,
          secondary: c.highlight,
          light: c.isDark ? c.surfaceMuted : Colors.white,
          outline: c.isDark ? c.accent : c.gradientStart,
        ),
      ),
    );
  }
}

class _FormPainter extends CustomPainter {
  _FormPainter({
    required this.form,
    required this.primary,
    required this.secondary,
    required this.light,
    required this.outline,
  });

  final DosageForm form;
  final Color primary;
  final Color secondary;
  final Color light;
  final Color outline;

  @override
  void paint(Canvas canvas, Size size) {
    // Everything is drawn on a 48 × 48 grid, then scaled.
    canvas.scale(size.width / 48);
    final fillPrimary = Paint()..color = primary;
    final fillSecondary = Paint()..color = secondary;
    final fillLight = Paint()..color = light;
    final stroke = Paint()
      ..color = outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    switch (form) {
      case DosageForm.tablet:
        canvas.drawCircle(const Offset(24, 24), 17, fillLight);
        canvas.drawCircle(const Offset(24, 24), 17, stroke);
        canvas.drawLine(const Offset(13, 35), const Offset(35, 13), stroke);
      case DosageForm.capsule:
        canvas.save();
        canvas.translate(24, 24);
        canvas.rotate(-math.pi / 4);
        final left = RRect.fromLTRBAndCorners(-19, -8, 0, 8,
            topLeft: const Radius.circular(8), bottomLeft: const Radius.circular(8));
        final right = RRect.fromLTRBAndCorners(0, -8, 19, 8,
            topRight: const Radius.circular(8), bottomRight: const Radius.circular(8));
        // Green and white, like the capsule in the app logo.
        canvas.drawRRect(left, fillPrimary);
        canvas.drawRRect(right, fillLight);
        canvas.drawRRect(
            RRect.fromLTRBR(-19, -8, 19, 8, const Radius.circular(8)), stroke);
        canvas.drawLine(const Offset(-12, -3), const Offset(-6, -3),
            Paint()
              ..color = Colors.white.withValues(alpha: 0.7)
              ..strokeWidth = 2.5
              ..strokeCap = StrokeCap.round);
        canvas.restore();
      case DosageForm.liquid:
        canvas.drawRRect(RRect.fromLTRBR(18, 4, 30, 10, const Radius.circular(2)), fillSecondary);
        canvas.drawRect(const Rect.fromLTRB(20, 10, 28, 15), fillLight);
        canvas.drawRect(const Rect.fromLTRB(20, 10, 28, 15), stroke);
        final body = RRect.fromLTRBR(11, 15, 37, 44, const Radius.circular(6));
        canvas.drawRRect(body, fillLight);
        canvas.save();
        canvas.clipRRect(body);
        canvas.drawRect(const Rect.fromLTRB(11, 27, 37, 44), fillPrimary);
        canvas.restore();
        canvas.drawRRect(body, stroke);
      case DosageForm.injection:
        canvas.save();
        canvas.translate(24, 24);
        canvas.rotate(math.pi / 4);
        canvas.drawLine(const Offset(0, -21), const Offset(0, -15), stroke); // needle
        final barrel = RRect.fromLTRBR(-6, -15, 6, 9, const Radius.circular(2));
        canvas.drawRRect(barrel, fillLight);
        canvas.drawRect(const Rect.fromLTRB(-6, -15, 6, -3), fillPrimary);
        canvas.drawRRect(barrel, stroke);
        canvas.drawLine(const Offset(0, 9), const Offset(0, 18), stroke); // plunger
        canvas.drawLine(const Offset(-7, 19), const Offset(7, 19), stroke);
        canvas.restore();
      case DosageForm.inhaler:
        final canister = RRect.fromLTRBR(14, 4, 26, 26, const Radius.circular(4));
        canvas.drawRRect(canister, fillSecondary);
        final body = Path()
          ..moveTo(11, 18)
          ..lineTo(29, 18)
          ..lineTo(29, 30)
          ..lineTo(41, 30)
          ..lineTo(41, 42)
          ..lineTo(11, 42)
          ..close();
        canvas.drawPath(body, fillPrimary);
        canvas.drawPath(body, stroke..color = primary);
        stroke.color = outline;
      case DosageForm.drops:
        canvas.drawRRect(RRect.fromLTRBR(18, 3, 30, 14, const Radius.circular(6)), fillSecondary);
        final tube = Path()
          ..moveTo(20, 14)
          ..lineTo(28, 14)
          ..lineTo(26, 30)
          ..lineTo(24, 34)
          ..lineTo(22, 30)
          ..close();
        canvas.drawPath(tube, fillLight);
        canvas.drawPath(tube, stroke);
        final drop = Path()
          ..moveTo(24, 37)
          ..quadraticBezierTo(28, 42, 24, 45)
          ..quadraticBezierTo(20, 42, 24, 37);
        canvas.drawPath(drop, fillPrimary);
      case DosageForm.cream:
        canvas.save();
        canvas.translate(24, 24);
        canvas.rotate(-math.pi / 6);
        final tube = Path()
          ..moveTo(-10, -19)
          ..lineTo(10, -19)
          ..lineTo(7, 12)
          ..lineTo(-7, 12)
          ..close();
        canvas.drawPath(tube, fillLight);
        canvas.drawRect(const Rect.fromLTRB(-9, -8, 9, 2), fillPrimary);
        canvas.drawPath(tube, stroke);
        canvas.drawRRect(RRect.fromLTRBR(-5, 12, 5, 20, const Radius.circular(2)), fillSecondary);
        canvas.restore();
      case DosageForm.other:
        final box = RRect.fromLTRBR(7, 13, 41, 41, const Radius.circular(6));
        canvas.drawRRect(box, fillSecondary);
        canvas.drawRRect(RRect.fromLTRBR(17, 7, 31, 13, const Radius.circular(3)), fillPrimary);
        final white = Paint()
          ..color = Colors.white
          ..strokeWidth = 3.5
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(const Offset(24, 20), const Offset(24, 34), white);
        canvas.drawLine(const Offset(17, 27), const Offset(31, 27), white);
    }
  }

  @override
  bool shouldRepaint(_FormPainter old) =>
      old.form != form ||
      old.primary != primary ||
      old.secondary != secondary ||
      old.light != light ||
      old.outline != outline;
}
