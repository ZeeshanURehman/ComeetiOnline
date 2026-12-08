import 'package:material_ui/material_ui.dart';

/// Paints a soft elliptical contact shadow: a radial gradient drawn as a
/// circle and squashed vertically, so the falloff follows the ellipse.
void paintSoftShadow(
  Canvas canvas, {
  required Offset center,
  required double width,
  required double height,
  required Color color,
}) {
  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.scale(1, height / width);
  final r = width / 2;
  canvas.drawCircle(
    Offset.zero,
    r,
    Paint()
      ..shader = RadialGradient(
        colors: [
          color,
          color.withValues(alpha: color.a * 0.45),
          color.withValues(alpha: 0),
        ],
        stops: const [0, 0.45, 1],
      ).createShader(Rect.fromCircle(center: Offset.zero, radius: r)),
  );
  canvas.restore();
}
