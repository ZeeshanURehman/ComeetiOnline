import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// A thin tilted ring orbiting an object, as in the approved storyboard:
/// the back half is painted behind [child] and the front half over it.
class OrbitRing extends StatelessWidget {
  const OrbitRing({
    super.key,
    required this.child,
    this.tilt = -0.22,
    this.widthFactor = 1.15,
    this.heightFactor = 0.32,
    this.yOffset = 0.12,
    this.color = ZyvoColors.maroonSoft,
  });

  final Widget child;
  final double tilt, widthFactor, heightFactor, yOffset;
  final Color color;

  @override
  Widget build(BuildContext context) {
    CustomPaint ring(bool front) => CustomPaint(
      painter: _RingPainter(
        front: front,
        tilt: tilt,
        widthFactor: widthFactor,
        heightFactor: heightFactor,
        yOffset: yOffset,
        color: color,
      ),
    );
    return ExcludeSemantics(
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.passthrough,
        children: [
          Positioned.fill(child: IgnorePointer(child: ring(false))),
          child,
          Positioned.fill(child: IgnorePointer(child: ring(true))),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.front,
    required this.tilt,
    required this.widthFactor,
    required this.heightFactor,
    required this.yOffset,
    required this.color,
  });

  final bool front;
  final double tilt, widthFactor, heightFactor, yOffset;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * (0.5 + yOffset)),
      width: size.width * widthFactor,
      height: size.width * heightFactor,
    );
    canvas.save();
    canvas.translate(rect.center.dx, rect.center.dy);
    canvas.rotate(tilt);
    canvas.translate(-rect.center.dx, -rect.center.dy);
    final w = math.max(1.5, size.width * 0.012);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w
      ..shader = LinearGradient(
        colors: [
          color.withValues(alpha: 0.15),
          color.withValues(alpha: front ? 0.75 : 0.35),
          ZyvoColors.blush.withValues(alpha: 0.9),
          color.withValues(alpha: 0.15),
        ],
        stops: const [0, 0.4, 0.7, 1],
      ).createShader(rect);
    // Front: lower half of the ellipse; back: upper half.
    canvas.drawArc(rect, front ? 0 : math.pi, math.pi, false, paint);
    if (front) {
      // Soft highlight travelling along the front of the ring.
      canvas.drawArc(
        rect,
        math.pi * 0.3,
        math.pi * 0.25,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = w * 0.5
          ..color = Colors.white.withValues(alpha: 0.7),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.front != front ||
      old.tilt != tilt ||
      old.widthFactor != widthFactor ||
      old.heightFactor != heightFactor ||
      old.yOffset != yOffset ||
      old.color != color;
}

/// Layered blush and maroon waves along the bottom of the splash, as in
/// the approved storyboard. [progress] raises them into place (0..1).
class BrandWaves extends StatelessWidget {
  const BrandWaves({super.key, this.progress = 1, this.height = 220});

  final double progress;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(painter: _WavesPainter(progress)),
      ),
    );
  }
}

class _WavesPainter extends CustomPainter {
  _WavesPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final rise = (1 - progress.clamp(0.0, 1.0)) * h;
    canvas.translate(0, rise);

    final back = Path()
      ..moveTo(0, h * 0.35)
      ..cubicTo(w * 0.3, h * 0.05, w * 0.55, h * 0.5, w, h * 0.12)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      back,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [ZyvoColors.blush, ZyvoColors.mutedBlush],
        ).createShader(Offset.zero & size),
    );

    final front = Path()
      ..moveTo(0, h * 0.62)
      ..cubicTo(w * 0.35, h * 0.38, w * 0.6, h * 0.78, w, h * 0.4)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      front,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            ZyvoColors.maroonSoft,
            ZyvoColors.maroon,
            ZyvoColors.maroonDeep,
          ],
        ).createShader(Offset.zero & size),
    );
    // A thin satin highlight along the crest of the front wave.
    canvas.drawPath(
      Path()
        ..moveTo(0, h * 0.62)
        ..cubicTo(w * 0.35, h * 0.38, w * 0.6, h * 0.78, w, h * 0.4),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Colors.white.withValues(alpha: 0.35),
    );
  }

  @override
  bool shouldRepaint(_WavesPainter old) => old.progress != progress;
}

/// A soft white display podium (a short cylinder) for product art.
class Podium extends StatelessWidget {
  const Podium({super.key, this.width = 160});

  final double width;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size(width, width * 0.32),
      painter: _PodiumPainter(),
    ),
  );
}

class _PodiumPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final topH = w * 0.2;
    final top = Rect.fromLTWH(0, 0, w, topH);
    final body = Path()
      ..moveTo(0, topH / 2)
      ..lineTo(0, h - topH / 2)
      ..arcTo(Rect.fromLTWH(0, h - topH, w, topH), math.pi, -math.pi, false)
      ..lineTo(w, topH / 2)
      ..close();
    canvas.drawPath(
      body,
      Paint()
        ..shader = const LinearGradient(
          colors: [
            Color(0xFFE9E1E4),
            Colors.white,
            Color(0xFFF2ECEE),
            Color(0xFFD8CED2),
          ],
          stops: [0, 0.35, 0.7, 1],
        ).createShader(Offset.zero & size),
    );
    canvas.drawOval(
      top,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.3, -0.4),
          colors: [Colors.white, Color(0xFFF1EBED)],
        ).createShader(top),
    );
    canvas.drawOval(
      top,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0x1A6E2438),
    );
  }

  @override
  bool shouldRepaint(_PodiumPainter old) => false;
}
