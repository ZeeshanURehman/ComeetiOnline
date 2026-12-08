import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'gift_box.dart';

/// Kinds of illustrative prize art. Chosen from the prize title.
enum PrizeKind { phone, headphones, watch, tv, laptop, gift }

PrizeKind prizeKindFor(String prizeTitle) {
  final t = prizeTitle.toLowerCase();
  if (RegExp(r'\b(tv|television|led|lcd)\b').hasMatch(t)) return PrizeKind.tv;
  if (t.contains('phone') || t.contains('mobile')) return PrizeKind.phone;
  if (t.contains('headphone') || t.contains('earbud') || t.contains('airpod')) {
    return PrizeKind.headphones;
  }
  if (t.contains('watch')) return PrizeKind.watch;
  if (t.contains('laptop') || t.contains('notebook') || t.contains('macbook')) {
    return PrizeKind.laptop;
  }
  return PrizeKind.gift;
}

/// Soft studio-style vector illustration of a prize (no image assets):
/// gradients for satin and matte materials, a highlight, and a floor shadow.
/// Illustrative only, never a photo of a specific product.
class PrizeArt extends StatelessWidget {
  const PrizeArt({
    super.key,
    required this.kind,
    this.size = 140,
    this.shadow = true,
  });

  final PrizeKind kind;
  final double size;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    if (kind == PrizeKind.gift) {
      return GiftBox(size: size, yaw: -0.5);
    }
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.square(size),
          painter: _PrizePainter(kind, shadow),
        ),
      ),
    );
  }
}

class _PrizePainter extends CustomPainter {
  _PrizePainter(this.kind, this.shadow);

  final PrizeKind kind;
  final bool shadow;

  static Shader _lin(
    Rect r,
    List<Color> c, {
    Alignment begin = Alignment.topLeft,
    Alignment end = Alignment.bottomRight,
  }) => LinearGradient(begin: begin, end: end, colors: c).createShader(r);

  void _floor(Canvas canvas, Size s, double width, double y) {
    if (!shadow) return;
    final r = Rect.fromCenter(
      center: Offset(s.width / 2, y),
      width: width,
      height: width * 0.16,
    );
    canvas.drawOval(
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            ZyvoColors.ink.withValues(alpha: 0.28),
            ZyvoColors.ink.withValues(alpha: 0),
          ],
        ).createShader(r),
    );
  }

  void _gloss(Canvas canvas, Path clip, Rect r) {
    canvas.save();
    canvas.clipPath(clip);
    final band = Path()
      ..moveTo(r.left, r.top + r.height * 0.15)
      ..lineTo(r.left + r.width * 0.55, r.top)
      ..lineTo(r.left + r.width * 0.8, r.top)
      ..lineTo(r.left, r.top + r.height * 0.5)
      ..close();
    canvas.drawPath(
      band,
      Paint()..color = Colors.white.withValues(alpha: 0.16),
    );
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width;
    switch (kind) {
      case PrizeKind.phone:
        _floor(canvas, s, w * 0.5, w * 0.92);
        canvas.save();
        canvas.translate(w / 2, w / 2);
        canvas.rotate(-0.12);
        canvas.translate(-w / 2, -w / 2);
        final body = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(w / 2, w * 0.48),
            width: w * 0.44,
            height: w * 0.82,
          ),
          Radius.circular(w * 0.08),
        );
        // Side edge for depth.
        canvas.drawRRect(
          body.shift(Offset(w * 0.025, w * 0.015)),
          Paint()..color = ZyvoColors.maroonDeep,
        );
        canvas.drawRRect(
          body,
          Paint()
            ..shader = _lin(body.outerRect, [
              const Color(0xFF3B2A31),
              ZyvoColors.ink,
            ]),
        );
        final screen = body.deflate(w * 0.022);
        canvas.drawRRect(
          screen,
          Paint()
            ..shader = _lin(screen.outerRect, [
              ZyvoColors.blush,
              ZyvoColors.sage,
              const Color(0xFFCFE0D2),
            ]),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(w / 2, screen.top + w * 0.035),
              width: w * 0.1,
              height: w * 0.028,
            ),
            Radius.circular(w),
          ),
          Paint()..color = const Color(0xFF2C2026),
        );
        _gloss(canvas, Path()..addRRect(screen), screen.outerRect);
        canvas.restore();
      case PrizeKind.headphones:
        _floor(canvas, s, w * 0.7, w * 0.9);
        final band = Path()
          ..addArc(
            Rect.fromCenter(
              center: Offset(w / 2, w * 0.5),
              width: w * 0.66,
              height: w * 0.7,
            ),
            math.pi,
            math.pi,
          );
        canvas.drawPath(
          band,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = w * 0.075
            ..strokeCap = StrokeCap.round
            ..color = ZyvoColors.ink,
        );
        canvas.drawPath(
          band,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = w * 0.03
            ..strokeCap = StrokeCap.round
            ..color = Colors.white.withValues(alpha: 0.18),
        );
        for (final side in [-1.0, 1.0]) {
          final cup = RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(w / 2 + side * w * 0.31, w * 0.62),
              width: w * 0.2,
              height: w * 0.32,
            ),
            Radius.circular(w * 0.09),
          );
          canvas.drawRRect(
            cup.shift(Offset(side * -w * 0.03, 0)),
            Paint()..color = ZyvoColors.maroonDeep,
          );
          canvas.drawRRect(
            cup,
            Paint()
              ..shader = _lin(cup.outerRect, [
                ZyvoColors.maroonSoft,
                ZyvoColors.maroon,
              ]),
          );
          _gloss(canvas, Path()..addRRect(cup), cup.outerRect);
        }
      case PrizeKind.watch:
        _floor(canvas, s, w * 0.45, w * 0.94);
        final strap = Rect.fromCenter(
          center: Offset(w / 2, w * 0.5),
          width: w * 0.26,
          height: w * 0.86,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(strap, Radius.circular(w * 0.06)),
          Paint()
            ..shader = _lin(
              strap,
              [ZyvoColors.sageDeep, ZyvoColors.sage],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
        );
        final face = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(w / 2, w * 0.5),
            width: w * 0.42,
            height: w * 0.48,
          ),
          Radius.circular(w * 0.11),
        );
        canvas.drawRRect(
          face.shift(Offset(w * 0.02, w * 0.02)),
          Paint()..color = const Color(0xFF2C2026),
        );
        canvas.drawRRect(
          face,
          Paint()
            ..shader = _lin(face.outerRect, [
              const Color(0xFF4A3940),
              ZyvoColors.ink,
            ]),
        );
        final dial = face.deflate(w * 0.035);
        canvas.drawRRect(
          dial,
          Paint()
            ..shader = _lin(dial.outerRect, [
              ZyvoColors.maroonSoft,
              ZyvoColors.maroon,
            ]),
        );
        final c = dial.center;
        final hand = Paint()
          ..color = Colors.white
          ..strokeWidth = w * 0.018
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(c, c.translate(0, -w * 0.1), hand);
        canvas.drawLine(c, c.translate(w * 0.07, w * 0.03), hand);
        _gloss(canvas, Path()..addRRect(dial), dial.outerRect);
      case PrizeKind.tv:
        _floor(canvas, s, w * 0.6, w * 0.86);
        final frame = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(w / 2, w * 0.44),
            width: w * 0.86,
            height: w * 0.54,
          ),
          Radius.circular(w * 0.03),
        );
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset(w / 2, w * 0.78),
            width: w * 0.06,
            height: w * 0.14,
          ),
          Paint()..color = ZyvoColors.ink,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(w / 2, w * 0.84),
              width: w * 0.36,
              height: w * 0.035,
            ),
            Radius.circular(w),
          ),
          Paint()..color = ZyvoColors.ink,
        );
        canvas.drawRRect(frame, Paint()..color = const Color(0xFF2C2026));
        final screen = frame.deflate(w * 0.02);
        canvas.drawRRect(
          screen,
          Paint()
            ..shader = _lin(screen.outerRect, [
              ZyvoColors.maroonSoft,
              ZyvoColors.blush,
              ZyvoColors.sage,
            ]),
        );
        _gloss(canvas, Path()..addRRect(screen), screen.outerRect);
      case PrizeKind.laptop:
        _floor(canvas, s, w * 0.8, w * 0.82);
        final lid = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(w / 2, w * 0.44),
            width: w * 0.7,
            height: w * 0.46,
          ),
          Radius.circular(w * 0.03),
        );
        canvas.drawRRect(lid, Paint()..color = const Color(0xFF3B2A31));
        final screen = lid.deflate(w * 0.022);
        canvas.drawRRect(
          screen,
          Paint()
            ..shader = _lin(screen.outerRect, [
              ZyvoColors.sage,
              ZyvoColors.blush,
            ]),
        );
        _gloss(canvas, Path()..addRRect(screen), screen.outerRect);
        final base = Path()
          ..moveTo(w * 0.1, w * 0.7)
          ..lineTo(w * 0.9, w * 0.7)
          ..lineTo(w * 0.96, w * 0.77)
          ..lineTo(w * 0.04, w * 0.77)
          ..close();
        canvas.drawPath(
          base,
          Paint()
            ..shader = _lin(
              base.getBounds(),
              [const Color(0xFFE9E4E6), const Color(0xFFC9C0C4)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
        );
      case PrizeKind.gift:
        break;
    }
  }

  @override
  bool shouldRepaint(_PrizePainter old) =>
      old.kind != kind || old.shadow != shadow;
}
