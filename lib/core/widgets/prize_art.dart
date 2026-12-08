import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'gift_box.dart';
import 'soft_shadow.dart';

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
    paintSoftShadow(
      canvas,
      center: Offset(s.width / 2, y),
      width: width,
      height: width * 0.16,
      color: ZyvoColors.maroonDeep.withValues(alpha: 0.3),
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
        _phone(canvas, s);
      case PrizeKind.headphones:
        _headphones(canvas, s);
      case PrizeKind.watch:
        _watch(canvas, s);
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

  // Studio-lit product drawings. Light comes from the upper left; every
  // part gets a body gradient, a soft specular highlight and contact shading.

  static const _deep = Color(0xFF5C1C2E);
  static const _shine = Color(0xFFD9879C);

  Shader _metal(Rect r) => const LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFFF4F1F2),
      Color(0xFFB9B1B5),
      Color(0xFFEDE8EA),
      Color(0xFF9E959A),
    ],
    stops: [0, 0.35, 0.6, 1],
  ).createShader(r);

  void _phone(Canvas canvas, Size s) {
    final w = s.width;
    _floor(canvas, s, w * 0.46, w * 0.93);
    canvas.save();
    canvas.translate(w / 2, w / 2);
    canvas.rotate(0.16);
    canvas.translate(-w / 2, -w / 2);
    final body = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(w / 2, w * 0.48),
        width: w * 0.46,
        height: w * 0.86,
      ),
      Radius.circular(w * 0.085),
    );
    // Side thickness.
    canvas.drawRRect(
      body.shift(Offset(w * 0.028, w * 0.012)),
      Paint()..color = _deep,
    );
    // Metal frame, then the back glass.
    canvas.drawRRect(
      body,
      Paint()
        ..shader = _lin(body.outerRect, [_shine, ZyvoColors.maroon, _deep]),
    );
    final glass = body.deflate(w * 0.012);
    canvas.drawRRect(
      glass,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFC0647D), ZyvoColors.maroon, Color(0xFF7A2840)],
          stops: [0, 0.45, 1],
        ).createShader(glass.outerRect),
    );
    // Camera module with three lenses and a flash.
    final module = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        glass.left + w * 0.035,
        glass.top + w * 0.035,
        w * 0.22,
        w * 0.22,
      ),
      Radius.circular(w * 0.055),
    );
    canvas.drawRRect(
      module.shift(Offset(w * 0.006, w * 0.008)),
      Paint()..color = _deep.withValues(alpha: 0.6),
    );
    canvas.drawRRect(
      module,
      Paint()
        ..shader = _lin(module.outerRect, [
          const Color(0xFFB35A72),
          const Color(0xFF8A3550),
        ]),
    );
    final lens = w * 0.045;
    for (final o in [
      Offset(module.left + w * 0.06, module.top + w * 0.06),
      Offset(module.left + w * 0.06, module.top + w * 0.16),
      Offset(module.left + w * 0.16, module.top + w * 0.11),
    ]) {
      canvas.drawCircle(
        o,
        lens * 1.15,
        Paint()
          ..shader = _metal(Rect.fromCircle(center: o, radius: lens * 1.15)),
      );
      canvas.drawCircle(
        o,
        lens,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-0.3, -0.3),
            colors: [Color(0xFF4A4A5A), Color(0xFF111118)],
          ).createShader(Rect.fromCircle(center: o, radius: lens)),
      );
      canvas.drawCircle(
        o.translate(-lens * 0.3, -lens * 0.3),
        lens * 0.22,
        Paint()..color = Colors.white.withValues(alpha: 0.55),
      );
    }
    canvas.drawCircle(
      Offset(module.left + w * 0.165, module.top + w * 0.045),
      w * 0.014,
      Paint()..color = const Color(0xFFF6E7C9),
    );
    _gloss(canvas, Path()..addRRect(glass), glass.outerRect);
    canvas.restore();
  }

  void _headphones(Canvas canvas, Size s) {
    final w = s.width;
    _floor(canvas, s, w * 0.72, w * 0.92);
    final bandRect = Rect.fromCenter(
      center: Offset(w / 2, w * 0.5),
      width: w * 0.68,
      height: w * 0.74,
    );
    final band = Path()..addArc(bandRect, math.pi * 1.04, math.pi * 0.92);
    // Outer headband with a satin highlight and inner padding.
    canvas.drawPath(
      band,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.085
        ..strokeCap = StrokeCap.round
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_shine, ZyvoColors.maroon, _deep],
        ).createShader(bandRect),
    );
    canvas.drawPath(
      Path()..addArc(bandRect.deflate(w * 0.035), math.pi * 1.1, math.pi * 0.8),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.03
        ..strokeCap = StrokeCap.round
        ..color = _deep,
    );
    canvas.drawPath(
      Path()
        ..addArc(bandRect.inflate(w * 0.018), math.pi * 1.25, math.pi * 0.3),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.014
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.45),
    );
    for (final side in [-1.0, 1.0]) {
      final cx = w / 2 + side * w * 0.31;
      // Metal slider joining the band to the cup.
      final slider = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, w * 0.42),
          width: w * 0.035,
          height: w * 0.12,
        ),
        Radius.circular(w * 0.02),
      );
      canvas.drawRRect(slider, Paint()..shader = _metal(slider.outerRect));
      // Cup: shell seen at three quarters, cushion towards the centre.
      final shell = Rect.fromCenter(
        center: Offset(cx, w * 0.62),
        width: w * 0.22,
        height: w * 0.32,
      );
      final cushion = shell
          .shift(Offset(-side * w * 0.045, 0))
          .deflate(w * 0.008);
      canvas.drawOval(
        cushion,
        Paint()
          ..shader = RadialGradient(
            center: Alignment(side * 0.4, -0.2),
            colors: const [Color(0xFF8A3550), _deep, Color(0xFF3E1220)],
            stops: const [0, 0.7, 1],
          ).createShader(cushion),
      );
      canvas.drawOval(
        shell,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-0.35, -0.45),
            radius: 0.9,
            colors: [Color(0xFFD27A92), ZyvoColors.maroon, _deep],
            stops: [0, 0.5, 1],
          ).createShader(shell),
      );
      // Rim and specular highlight.
      canvas.drawOval(
        shell.deflate(w * 0.006),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.008
          ..color = Colors.white.withValues(alpha: 0.18),
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: shell.center.translate(-w * 0.03, -w * 0.07),
          width: w * 0.06,
          height: w * 0.1,
        ),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.32)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.01),
      );
    }
  }

  void _watch(Canvas canvas, Size s) {
    final w = s.width;
    _floor(canvas, s, w * 0.42, w * 0.95);
    // Strap, top and bottom, with a slight taper.
    for (final up in [true, false]) {
      final y0 = up ? w * 0.04 : w * 0.66;
      final strap = RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.37, y0, w * 0.26, w * 0.3),
        Radius.circular(w * 0.05),
      );
      canvas.drawRRect(
        strap,
        Paint()
          ..shader = const LinearGradient(
            colors: [
              _deep,
              ZyvoColors.maroon,
              Color(0xFFB45A72),
              ZyvoColors.maroon,
              _deep,
            ],
            stops: [0, 0.2, 0.5, 0.8, 1],
          ).createShader(strap.outerRect),
      );
    }
    // Case.
    final caseR = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(w / 2, w * 0.5),
        width: w * 0.44,
        height: w * 0.5,
      ),
      Radius.circular(w * 0.11),
    );
    canvas.drawRRect(
      caseR.shift(Offset(w * 0.015, w * 0.02)),
      Paint()..color = const Color(0xFF2A1F24).withValues(alpha: 0.5),
    );
    canvas.drawRRect(
      caseR,
      Paint()
        ..shader = _lin(caseR.outerRect, [_shine, ZyvoColors.maroon, _deep]),
    );
    // Crown.
    final crown = RRect.fromRectAndRadius(
      Rect.fromLTWH(caseR.right - w * 0.005, w * 0.42, w * 0.035, w * 0.08),
      Radius.circular(w * 0.015),
    );
    canvas.drawRRect(crown, Paint()..shader = _metal(crown.outerRect));
    // Glass face.
    final face = caseR.deflate(w * 0.025);
    canvas.drawRRect(
      face,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.3, -0.4),
          colors: [Color(0xFF3A2E34), Color(0xFF121014)],
        ).createShader(face.outerRect),
    );
    final c = face.center;
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6;
      final r = w * 0.15;
      canvas.drawCircle(
        c + Offset(math.cos(a) * r, math.sin(a) * r),
        i % 3 == 0 ? w * 0.01 : w * 0.005,
        Paint()..color = Colors.white.withValues(alpha: 0.7),
      );
    }
    final hand = Paint()
      ..strokeCap = StrokeCap.round
      ..color = Colors.white;
    canvas.drawLine(c, c.translate(0, -w * 0.1), hand..strokeWidth = w * 0.016);
    canvas.drawLine(
      c,
      c.translate(w * 0.075, w * 0.03),
      hand..strokeWidth = w * 0.016,
    );
    canvas.drawLine(
      c,
      c.translate(-w * 0.04, w * 0.11),
      Paint()
        ..strokeWidth = w * 0.006
        ..color = _shine,
    );
    canvas.drawCircle(c, w * 0.014, Paint()..color = _shine);
    _gloss(canvas, Path()..addRRect(face), face.outerRect);
  }

  @override
  bool shouldRepaint(_PrizePainter old) =>
      old.kind != kind || old.shadow != shadow;
}
