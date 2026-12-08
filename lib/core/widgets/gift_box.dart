import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'soft_shadow.dart';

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
  static const _whiteShade = Color(0xFFD6CCD1);
  static const _ribbonShade = Color(0xFF52142A);
  static const _ribbonLight = Color(0xFFC0627C);
  static const _interior = Color(0xFFEFE6E9);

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
      final light = (0.58 + 0.42 * math.max(0, n.dot(_light.norm()))).clamp(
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
      openTop: lidAngle > 0.08 || lidLift > 0.05,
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
    for (final (w, h, a) in [(0.95, 0.2, 0.2), (0.62, 0.1, 0.3)]) {
      paintSoftShadow(
        canvas,
        center: floor.translate(0, size.width * 0.015),
        width: size.width * w,
        height: size.width * h,
        color: ZyvoColors.maroonDeep.withValues(alpha: a),
      );
    }

    faces.sort((a, b) => b.depth.compareTo(a.depth));
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.6, size.width * 0.003)
      ..color = const Color(0x12514047);
    for (final f in faces) {
      final pts = f.points.map(_project).toList();
      final path = Path()..addPolygon(pts, true);
      canvas.drawPath(path, _facePaint(f, pts));
      if (!f.isRibbon) {
        canvas.drawPath(path, edge);
        // Soft specular line along the upper edge of lit faces.
        if (!f.isOpening && f.color.computeLuminance() > 0.8) {
          final top = _upperEdge(pts);
          canvas.drawLine(
            top.$1,
            top.$2,
            Paint()
              ..strokeWidth = math.max(0.8, size.width * 0.004)
              ..strokeCap = StrokeCap.round
              ..color = Colors.white.withValues(alpha: 0.9 * f.opacity),
          );
        }
      }
    }

    if (glow > 0.01) {
      for (final f in faces.where((f) => f.isOpening)) {
        _paintLight(canvas, size, f.points.map(_project).toList());
      }
    }
    if (bow > 0.01) _paintBow(canvas, size);
  }

  /// Studio shading for a face: white card gets a soft top-to-bottom
  /// falloff (ambient occlusion near the floor); the satin ribbon gets a
  /// bright sheen across its width.
  Paint _facePaint(_Face f, List<Offset> pts) {
    final a = f.opacity;
    if (f.isOpening) {
      final b = (Path()..addPolygon(pts, true)).getBounds();
      return Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFFD9CDD2).withValues(alpha: a),
            f.color.withValues(alpha: a),
          ],
        ).createShader(b);
    }
    if (f.isRibbon) {
      // Across the band: the two shorter opposite edges give its width.
      final e01 = (pts[1] - pts[0]).distance;
      final e12 = (pts[2] - pts[1]).distance;
      final (from, to) = e01 < e12 ? (pts[0], pts[1]) : (pts[1], pts[2]);
      final dark = Color.lerp(_ribbonShade, f.color, 0.55)!;
      final light = Color.lerp(f.color, _ribbonLight, 0.55)!;
      return Paint()
        ..shader = ui.Gradient.linear(
          from,
          to,
          [
            dark.withValues(alpha: a),
            light.withValues(alpha: a),
            f.color.withValues(alpha: a),
            dark.withValues(alpha: a),
          ],
          const [0, 0.35, 0.65, 1],
        );
    }
    final b = (Path()..addPolygon(pts, true)).getBounds();
    final top = Color.lerp(f.color, Colors.white, 0.35)!;
    final bottom = Color.lerp(f.color, const Color(0xFFC9BCC2), 0.28)!;
    return Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          top.withValues(alpha: a),
          bottom.withValues(alpha: a),
        ],
      ).createShader(b);
  }

  /// The edge of a projected quad that is highest on screen.
  (Offset, Offset) _upperEdge(List<Offset> pts) {
    var best = (pts[0], pts[1]);
    var bestY = double.infinity;
    for (var i = 0; i < pts.length; i++) {
      final p = pts[i], q = pts[(i + 1) % pts.length];
      final y = (p.dy + q.dy) / 2;
      if (y < bestY) {
        bestY = y;
        best = (p, q);
      }
    }
    return best;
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
            ZyvoColors.champagne.withValues(alpha: 0.55 * g),
            const Color(0xFFFFF6E6).withValues(alpha: 0.22 * g),
            const Color(0xFFFFF6E6).withValues(alpha: 0),
          ],
        ).createShader(beam.getBounds()),
    );
  }

  void _paintBow(Canvas canvas, Size size) {
    final top = _project(_world(_lid(const _V(0, _h + _lidH + 0.01, 0))));
    final s = size.width * 0.14;
    final loosen = bowLoosen.clamp(0.0, 1.0);
    final alpha = bow.clamp(0.0, 1.0);
    Color c(Color x, [double k = 1]) => x.withValues(alpha: alpha * k);

    // Tails: satin strips with notched ends that slip down the sides as the
    // bow unties.
    for (final side in [-1.0, 1.0]) {
      final wave = 0.25 * math.sin(loosen * math.pi);
      final p0 = top;
      final p1 = top.translate(
        side * s * (0.45 + 0.3 * loosen),
        s * (0.45 + 0.25 * loosen),
      );
      final p2 = top.translate(
        side * s * (0.8 + 0.4 * loosen + wave),
        s * (0.55 + 0.9 * loosen),
      );
      final end = top.translate(
        side * s * (1.0 + 0.5 * loosen),
        s * (1.15 + 1.3 * loosen),
      );
      final w = s * 0.17;
      final tail = Path()
        ..moveTo(p0.dx - w * 0.6, p0.dy)
        ..cubicTo(p1.dx - w, p1.dy, p2.dx - w, p2.dy, end.dx - w, end.dy)
        ..lineTo(end.dx, end.dy - w * 0.7) // notch
        ..lineTo(end.dx + w, end.dy)
        ..cubicTo(p2.dx + w, p2.dy, p1.dx + w, p1.dy, p0.dx + w * 0.6, p0.dy)
        ..close();
      canvas.drawPath(
        tail,
        Paint()
          ..shader = ui.Gradient.linear(p0, end, [
            c(ZyvoColors.maroon),
            c(ZyvoColors.maroonDeep),
          ]),
      );
      canvas.drawPath(
        Path()
          ..moveTo(p0.dx, p0.dy)
          ..cubicTo(p1.dx, p1.dy, p2.dx, p2.dy, end.dx, end.dy - w * 0.7),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.35
          ..color = c(_ribbonLight, 0.45),
      );
    }

    // Loops: full satin loops with an inner fold, opening and rotating
    // apart as the bow unties.
    for (final side in [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(top.dx, top.dy);
      canvas.rotate(side * (0.38 + 0.35 * loosen));
      final w = s * (1.08 - 0.25 * loosen);
      final loop = Path()
        ..moveTo(0, 0)
        ..cubicTo(
          side * w * 0.25,
          -w * 1.0,
          side * w * 1.35,
          -w * 0.85,
          side * w * 1.12,
          -w * 0.12,
        )
        ..cubicTo(side * w * 0.95, w * 0.3, side * w * 0.35, w * 0.18, 0, 0)
        ..close();
      final bounds = loop.getBounds();
      canvas.drawPath(
        loop,
        Paint()
          ..shader = RadialGradient(
            center: Alignment(side * 0.1, -0.35),
            radius: 0.9,
            colors: [
              c(_ribbonLight),
              c(ZyvoColors.maroon),
              c(ZyvoColors.maroonDeep),
            ],
            stops: const [0, 0.45, 1],
          ).createShader(bounds),
      );
      // The inside of the loop, seen through its opening.
      final fold = Path()
        ..moveTo(side * w * 0.18, -w * 0.08)
        ..cubicTo(
          side * w * 0.4,
          -w * 0.62,
          side * w * 0.95,
          -w * 0.55,
          side * w * 0.9,
          -w * 0.18,
        )
        ..cubicTo(
          side * w * 0.75,
          w * 0.05,
          side * w * 0.4,
          w * 0.05,
          side * w * 0.18,
          -w * 0.08,
        )
        ..close();
      canvas.save();
      canvas.scale(0.82);
      canvas.drawPath(fold, Paint()..color = c(_ribbonShade, 0.38));
      canvas.restore();
      // Satin highlight along the top of the loop.
      canvas.drawPath(
        Path()
          ..moveTo(side * w * 0.15, -w * 0.45)
          ..quadraticBezierTo(
            side * w * 0.6,
            -w * 0.95,
            side * w * 1.1,
            -w * 0.5,
          ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = w * 0.09
          ..color = Colors.white.withValues(alpha: 0.35 * alpha),
      );
      canvas.restore();
    }
    // Knot.
    final knot = Rect.fromCenter(
      center: top.translate(0, -s * 0.05),
      width: s * 0.5 * (1 - 0.3 * loosen),
      height: s * 0.42 * (1 - 0.3 * loosen),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(knot, Radius.circular(s * 0.16)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [c(ZyvoColors.maroonSoft), c(ZyvoColors.maroonDeep)],
        ).createShader(knot),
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
