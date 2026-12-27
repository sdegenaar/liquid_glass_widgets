import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../models/takt_models.dart';

/// Geometric Braun / Dieter Rams routine glyph drawn with crisp uniform
/// strokes (matches the blush-pink dumbbell & butter-cream steering-wheel
/// bento cards seen in the reference clip).
class BraunRoutineGlyph extends StatelessWidget {
  const BraunRoutineGlyph({
    super.key,
    required this.kind,
    required this.color,
    this.size = 34.0,
  });

  final TaktGlyphKind kind;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _BraunRoutineGlyphPainter(kind: kind, color: color),
      ),
    );
  }
}

class _BraunRoutineGlyphPainter extends CustomPainter {
  const _BraunRoutineGlyphPainter({
    required this.kind,
    required this.color,
  });

  final TaktGlyphKind kind;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final cx = size.width / 2;
    final cy = size.height / 2;

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.085
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    switch (kind) {
      case TaktGlyphKind.dumbbell:
        // Signature minimalist barbell / dumbbell (matches the pink card).
        final barY = cy;
        canvas.drawLine(
          Offset(s * 0.08, barY),
          Offset(s * 0.92, barY),
          stroke,
        );
        // Inner tall plates.
        canvas.drawLine(
          Offset(s * 0.25, cy - s * 0.28),
          Offset(s * 0.25, cy + s * 0.28),
          stroke..strokeWidth = s * 0.095,
        );
        canvas.drawLine(
          Offset(s * 0.75, cy - s * 0.28),
          Offset(s * 0.75, cy + s * 0.28),
          stroke,
        );
        // Outer compact plates.
        canvas.drawLine(
          Offset(s * 0.13, cy - s * 0.17),
          Offset(s * 0.13, cy + s * 0.17),
          stroke..strokeWidth = s * 0.085,
        );
        canvas.drawLine(
          Offset(s * 0.87, cy - s * 0.17),
          Offset(s * 0.87, cy + s * 0.17),
          stroke,
        );

      case TaktGlyphKind.wheel:
        // Minimalist steering wheel / mobility ring (matches the cream card).
        final r = s * 0.36;
        canvas.drawCircle(Offset(cx, cy), r, stroke);
        canvas.drawCircle(
          Offset(cx, cy),
          s * 0.07,
          Paint()..color = color,
        );
        // Horizontal upper spokes + lower vertical spoke.
        canvas.drawLine(
          Offset(cx - r * 0.95, cy - r * 0.12),
          Offset(cx + r * 0.95, cy - r * 0.12),
          stroke,
        );
        canvas.drawLine(
          Offset(cx, cy),
          Offset(cx, cy + r * 0.95),
          stroke,
        );

      case TaktGlyphKind.track:
        // Concentric stadium running track oval.
        final outer = RRect.fromRectAndRadius(
          Rect.fromCenter(
              center: Offset(cx, cy), width: s * 0.82, height: s * 0.54),
          Radius.circular(s * 0.27),
        );
        final inner = RRect.fromRectAndRadius(
          Rect.fromCenter(
              center: Offset(cx, cy), width: s * 0.50, height: s * 0.24),
          Radius.circular(s * 0.12),
        );
        canvas.drawRRect(outer, stroke);
        canvas.drawRRect(inner, stroke..strokeWidth = s * 0.072);

      case TaktGlyphKind.bolt:
        // Crisp geometric output lightning pulse.
        final path = Path()
          ..moveTo(cx + s * 0.06, s * 0.12)
          ..lineTo(cx - s * 0.22, cy + s * 0.04)
          ..lineTo(cx + s * 0.02, cy + s * 0.04)
          ..lineTo(cx - s * 0.06, s * 0.88)
          ..lineTo(cx + s * 0.22, cy - s * 0.04)
          ..lineTo(cx - s * 0.02, cy - s * 0.04)
          ..close();
        canvas.drawPath(path, stroke);

      case TaktGlyphKind.rings:
        // Interlocking concentric cadence rings.
        final r = s * 0.25;
        canvas.drawCircle(Offset(cx - s * 0.13, cy), r, stroke);
        canvas.drawCircle(Offset(cx + s * 0.13, cy), r, stroke);

      case TaktGlyphKind.breath:
        // Balanced 4-count geometric breath petals.
        final r = s * 0.34;
        for (var i = 0; i < 4; i++) {
          final a = i * (math.pi / 2);
          final p =
              Offset(cx + math.cos(a) * r * 0.45, cy + math.sin(a) * r * 0.45);
          canvas.drawCircle(p, r * 0.42, stroke..strokeWidth = s * 0.072);
        }
    }
  }

  @override
  bool shouldRepaint(covariant _BraunRoutineGlyphPainter oldDelegate) =>
      oldDelegate.kind != kind || oldDelegate.color != color;
}
