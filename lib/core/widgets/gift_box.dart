import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// A white gift box with a maroon satin ribbon, rendered in real 3D:
/// cuboids are rotated, projected with perspective, back-face culled,
/// depth-sorted and shaded from a light source. No image assets.
///
/// All animation inputs are plain values so the splash can drive them.
class GiftBox extends StatelessWidget {
  const GiftBox({
    super.key,
    this.yaw = -0.55,
    this.pitch = -0.38,
    this.lidAngle = 0,
    this.lidLift = 0,
    this.ribbon = 1,
    this.bow = 1,
    this.bowLoosen = 0,
    this.glow = 0,
    this.size = 220,
  });

  /// Rotation around the vertical axis (radians).
  final double yaw;

  /// Tilt towards the viewer (negative shows the top).
  final double pitch;

  /// Lid opening around its back hinge (radians, 0 = closed).
  final double lidAngle;

  /// Lid lifted off the box (box units).
  final double lidLift;

  /// Ribbon presence, 1 = wrapped, 0 = gone.
  final double ribbon;

  /// Bow presence, 1 = tied, 0 = gone.
  final double bow;

  /// 0 = tight bow, 1 = untied (loops open, tails float outward).
  final double bowLoosen;

  /// Light from inside the box, 0..1.
  final double glow;

  final double size;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        size: Size.square(size),
        painter: GiftBoxPainter(
          yaw: yaw,
          pitch: pitch,
          lidAngle: lidAngle,
          lidLift: lidLift,
          ribbon: ribbon,
          bow: bow,
          bowLoosen: bowLoosen,
          glow: glow,
        ),
      ),
    );
  }
}

class _V {
  const _V(this.x, this.y, this.z);
  final double x, y, z;
  _V operator -(_V o) => _V(x - o.x, y - o.y, z - o.z);
  _V operator +(_V o) => _V(x + o.x, y + o.y, z + o.z);
  _V cross(_V o) => _V(y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x);
  double dot(_V o) => x * o.x + y * o.y + z * o.z;
  _V norm() {
    final l = math.sqrt(x * x + y * y + z * z);
    return l == 0 ? this : _V(x / l, y / l, z / l);
  }
}

class _Face {
  _Face(
    this.points,
    this.color,
    this.depth,
    this.opacity,
    this.isRibbon, {
    this.isOpening = false,
  });
  final List<_V> points;
  final Color color;
  final double depth;
  final double opacity;
  final bool isRibbon;
  final bool isOpening;
}

class GiftBoxPainter extends CustomPainter {
  GiftBoxPainter({
    required this.yaw,
    required this.pitch,
    required this.lidAngle,
    required this.lidLift,
    required this.ribbon,
    required this.bow,
    required this.bowLoosen,
    required this.glow,
  });

  final double yaw, pitch, lidAngle, lidLift, ribbon, bow, bowLoosen, glow;

  // Box geometry (box units). Body: y 0..h, lid: y h..h+lidH.
  static const _h = 0.78;
  static const _half = 0.5;
  static const _lidHalf = 0.54;
  static const _lidH = 0.2;
  static const _band = 0.075;
  static const _camera = 4.6;
  static const _light = _V(-0.45, 0.85, -0.55);

  static const _white = Color(0xFFFFFFFF);
  static const _whiteShade = Color(0xFFCBC2C6);
  static const _ribbonShade = Color(0xFF4E1426);
  static const _interior = Color(0xFFE6DCDF);

  late double _unit;
  late Offset _origin;

  _V _lid(_V p) {
    // Lift, then rotate around the back hinge (y = h, z = +lidHalf).
    final lifted = _V(p.x, p.y + lidLift, p.z);
    final dy = lifted.y - (_h + lidLift);
    final dz = lifted.z - _lidHalf;
    final c = math.cos(lidAngle), s = math.sin(lidAngle);
    return _V(
      lifted.x,
      _h + lidLift + dy * c - dz * s,
      _lidHalf + dy * s + dz * c,
    );
  }

  _V _world(_V p) {
    // Rotate around the box centre: yaw, then pitch.
    final q = _V(p.x, p.y - (_h + _lidH) / 2, p.z);
    final cy = math.cos(yaw), sy = math.sin(yaw);
    final x1 = q.x * cy + q.z * sy;
    final z1 = -q.x * sy + q.z * cy;
    final cp = math.cos(pitch), sp = math.sin(pitch);
    final y2 = q.y * cp - z1 * sp;
    final z2 = q.y * sp + z1 * cp;
    return _V(x1, y2, z2 + _camera);
  }

  Offset _project(_V p) {
    final f = _camera / p.z;
    return Offset(_origin.dx + p.x * f * _unit, _origin.dy - p.y * f * _unit);
  }

  /// Adds the visible faces of an axis-aligned cuboid.
  void _cuboid(
    List<_Face> out,
    _V min,
    _V max,
    Color color, {
    bool lid = false,
    double opacity = 1,
    bool isRibbon = false,
    bool openTop = false,
    _V offset = const _V(0, 0, 0),
  }) {
    if (opacity <= 0.01) return;
    _V corner(double x, double y, double z) {
      final local = _V(x, y, z) + offset;
      return _world(lid ? _lid(local) : local);
    }

    final a = corner(min.x, min.y, min.z), b = corner(max.x, min.y, min.z);
    final c = corner(max.x, max.y, min.z), d = corner(min.x, max.y, min.z);
    final e = corner(min.x, min.y, max.z), f = corner(max.x, min.y, max.z);
    final g = corner(max.x, max.y, max.z), h = corner(min.x, max.y, max.z);
    // Outward-facing quads (counter-clockwise seen from outside).
    final quads = [
      [a, d, c, b], // front (-z)
      [f, g, h, e], // back (+z)
      [e, h, d, a], // left (-x)
      [b, c, g, f], // right (+x)
      [d, h, g, c], // top (+y)
      [e, a, b, f], // bottom (-y)
    ];
    for (var i = 0; i < quads.length; i++) {
      final q = quads[i];
      final n = (q[1] - q[0]).cross(q[3] - q[0]).norm();
      final centre = _V(
        (q[0].x + q[1].x + q[2].x + q[3].x) / 4,
        (q[0].y + q[1].y + q[2].y + q[3].y) / 4,
        (q[0].z + q[1].z + q[2].z + q[3].z) / 4,
      );
      if (n.dot(centre) >= 0) continue; // facing away from the camera
      if (openTop && i == 4) {
        // The open top shows the inside of the box.
        out.add(_Face(q, _interior, centre.z, opacity, false, isOpening: true));
        continue;
      }
      final light = (0.62 + 0.38 * math.max(0, n.dot(_light.norm()))).clamp(
        0.0,
        1.0,
      );
      final shade = Color.lerp(
        isRibbon ? _ribbonShade : _whiteShade,
        color,
        light,
      )!;
      out.add(_Face(q, shade, centre.z, opacity, isRibbon));
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    _unit = size.width * 0.36;
    _origin = Offset(size.width / 2, size.height * 0.56);

    final faces = <_Face>[];
    const maroon = ZyvoColors.maroon;
    final ribbonOpacity = ribbon.clamp(0.0, 1.0);
    // Ribbon bands slide down and away as they unwrap.
    final slide = _V(0, -(1 - ribbonOpacity) * 0.12, 0);

    // Body and its two ribbon bands (slightly proud of the surface).
    _cuboid(
      faces,
      const _V(-_half, 0, -_half),
      const _V(_half, _h, _half),
      _white,
      openTop: lidAngle > 0.08,
    );
    _cuboid(
      faces,
      const _V(-_band, 0, -_half - 0.006),
      const _V(_band, _h, _half + 0.006),
      maroon,
      opacity: ribbonOpacity,
      isRibbon: true,
      offset: slide,
    );
    _cuboid(
      faces,
      const _V(-_half - 0.006, 0, -_band),
      const _V(_half + 0.006, _h, _band),
      maroon,
      opacity: ribbonOpacity,
      isRibbon: true,
      offset: slide,
    );

    // Lid and its ribbon bands.
    _cuboid(
      faces,
      const _V(-_lidHalf, _h, -_lidHalf),
      const _V(_lidHalf, _h + _lidH, _lidHalf),
      _white,
      lid: true,
    );
    _cuboid(
      faces,
      const _V(-_band, _h, -_lidHalf - 0.006),
      const _V(_band, _h + _lidH + 0.006, _lidHalf + 0.006),
      maroon,
      lid: true,
      opacity: ribbonOpacity,
      isRibbon: true,
    );
    _cuboid(
      faces,
      const _V(-_lidHalf - 0.006, _h, -_band),
      const _V(_lidHalf + 0.006, _h + _lidH + 0.006, _band),
      maroon,
      lid: true,
      opacity: ribbonOpacity,
      isRibbon: true,
    );

    // Soft contact shadow on the floor.
    final floor = _project(_world(const _V(0, 0, 0)));
    final shadowRect = Rect.fromCenter(
      center: floor.translate(0, size.width * 0.03),
      width: size.width * 0.78,
      height: size.width * 0.16,
    );
    canvas.drawOval(
      shadowRect,
      Paint()
        ..shader = RadialGradient(
          colors: [
            ZyvoColors.ink.withValues(alpha: 0.32),
            ZyvoColors.ink.withValues(alpha: 0),
          ],
        ).createShader(shadowRect),
    );

    faces.sort((a, b) => b.depth.compareTo(a.depth));
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = const Color(0x14514047);
    for (final f in faces) {
      final path = Path()..addPolygon(f.points.map(_project).toList(), true);
      canvas.drawPath(
        path,
        Paint()..color = f.color.withValues(alpha: f.opacity),
      );
      if (!f.isRibbon) canvas.drawPath(path, edge);
    }

    if (glow > 0.01) {
      for (final f in faces.where((f) => f.isOpening)) {
        _paintLight(canvas, size, f.points.map(_project).toList());
      }
    }
    if (bow > 0.01) _paintBow(canvas, size);
  }

  /// Warm light inside the opening and a soft beam rising from it.
  void _paintLight(Canvas canvas, Size size, List<Offset> opening) {
    final g = glow.clamp(0.0, 1.0);
    final path = Path()..addPolygon(opening, true);
    final bounds = path.getBounds();
    canvas.drawPath(
      path,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFFBF2).withValues(alpha: g),
            ZyvoColors.champagne.withValues(alpha: 0.9 * g),
            const Color(0xFFE6DCDF).withValues(alpha: 0.2 * g),
          ],
          stops: const [0, 0.55, 1],
        ).createShader(bounds),
    );
    final beamHeight = size.height * 0.55 * g;
    final beam = Path()
      ..moveTo(bounds.left + bounds.width * 0.12, bounds.center.dy)
      ..lineTo(bounds.right - bounds.width * 0.12, bounds.center.dy)
      ..lineTo(bounds.right + bounds.width * 0.1, bounds.center.dy - beamHeight)
      ..lineTo(bounds.left - bounds.width * 0.1, bounds.center.dy - beamHeight)
      ..close();
    canvas.drawPath(
      beam,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            ZyvoColors.champagne.withValues(alpha: 0.75 * g),
            const Color(0xFFFFF6E6).withValues(alpha: 0.35 * g),
            const Color(0xFFFFF6E6).withValues(alpha: 0),
          ],
        ).createShader(beam.getBounds()),
    );
  }

  void _paintBow(Canvas canvas, Size size) {
    final top = _project(_world(_lid(const _V(0, _h + _lidH + 0.01, 0))));
    final s = size.width * 0.13;
    final loosen = bowLoosen.clamp(0.0, 1.0);
    final alpha = bow.clamp(0.0, 1.0);
    final fill = Paint()..color = ZyvoColors.maroon.withValues(alpha: alpha);
    final deep = Paint()
      ..color = ZyvoColors.maroonDeep.withValues(alpha: alpha);
    final sheen = Paint()..color = Colors.white.withValues(alpha: 0.22 * alpha);

    // Tails: slip loose and fall away down the sides as the bow unties.
    for (final side in [-1.0, 1.0]) {
      final wave = 0.25 * math.sin(loosen * math.pi);
      final tail = Path()
        ..moveTo(top.dx, top.dy)
        ..cubicTo(
          top.dx + side * s * (0.4 + 0.3 * loosen),
          top.dy + s * (0.5 + 0.2 * loosen),
          top.dx + side * s * (0.9 + 0.4 * loosen + wave),
          top.dy + s * (0.4 + 0.9 * loosen),
          top.dx + side * s * (1.1 + 0.5 * loosen),
          top.dy + s * (1.0 + 1.3 * loosen),
        );
      canvas.drawPath(
        tail,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.28
          ..strokeCap = StrokeCap.round
          ..color = ZyvoColors.maroonDeep.withValues(alpha: alpha),
      );
    }

    // Loops: open up and rotate apart as the bow unties.
    for (final side in [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(top.dx, top.dy);
      canvas.rotate(side * (0.45 + 0.35 * loosen));
      final w = s * (1.0 - 0.25 * loosen);
      final loop = Path()
        ..moveTo(0, 0)
        ..cubicTo(
          side * w * 0.3,
          -w * 0.9,
          side * w * 1.25,
          -w * 0.75,
          side * w * 1.05,
          -w * 0.12,
        )
        ..cubicTo(side * w * 0.9, w * 0.25, side * w * 0.35, w * 0.15, 0, 0)
        ..close();
      canvas.drawPath(loop, fill);
      final inner = Path()
        ..moveTo(side * w * 0.2, -w * 0.12)
        ..cubicTo(
          side * w * 0.4,
          -w * 0.55,
          side * w * 0.85,
          -w * 0.5,
          side * w * 0.8,
          -w * 0.2,
        );
      canvas.drawPath(
        inner,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.06
          ..color = ZyvoColors.maroonDeep.withValues(alpha: 0.6 * alpha),
      );
      canvas.drawCircle(Offset(side * w * 0.55, -w * 0.55), s * 0.08, sheen);
      canvas.restore();
    }
    canvas.drawCircle(
      top.translate(0, -s * 0.05),
      s * 0.22 * (1 - 0.3 * loosen),
      deep,
    );
  }

  @override
  bool shouldRepaint(GiftBoxPainter old) =>
      old.yaw != yaw ||
      old.pitch != pitch ||
      old.lidAngle != lidAngle ||
      old.lidLift != lidLift ||
      old.ribbon != ribbon ||
      old.bow != bow ||
      old.bowLoosen != bowLoosen ||
      old.glow != glow;
}
