import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/storage/preferences.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/decor.dart';
import '../../core/widgets/gift_box.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/prize_art.dart';
import '../../core/widgets/zyvo_brand.dart';

/// Becomes true once the splash animation has finished (once per launch).
/// The router keeps the splash on screen until then.
final splashDoneProvider = NotifierProvider<SplashDone, bool>(SplashDone.new);

class SplashDone extends Notifier<bool> {
  @override
  bool build() => false;

  void finish() => state = true;
}

/// Zyvo's gift-unboxing splash.
///
/// Timeline (full version, 3.0 s; returning users get the same story in
/// 1.6 s; reduced motion shows the final scene for half a second):
///   0.0–0.5  brand: wordmark, tagline, gift scales in and floats
///   0.5–1.2  the gift turns in 3D with a gentle tilt
///   1.2–1.8  the ribbon slides off and the bow unties
///   1.8–2.5  the lid opens, light, confetti, sparkles and prize objects
///   2.5–3.0  particles fade, then the app continues
/// Opening the app is never presented as winning anything.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this);
  bool _started = false;
  bool _reduced = false;
  bool _replay = false;
  bool _waiting = false;
  Timer? _hold;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    // Shown again only while a session reloads later on: no replay.
    _replay = ref.read(splashDoneProvider);
    if (_replay) return;
    _reduced = reduceMotion(context);
    final returning = ref.read(onboardingSeenProvider);
    if (_reduced) {
      _c.value = 1;
      _hold = Timer(const Duration(milliseconds: 500), _finish);
      return;
    }
    _c.duration = returning
        ? AppDurations.splashShort
        : AppDurations.splashFull;
    // A status listener (not the forward() future) so that skipping, which
    // replaces the running animation, still reports completion.
    _c.addStatusListener((status) {
      if (status == AnimationStatus.completed) _finish();
    });
    _c.forward();
  }

  /// Marks the animation as played. This never signs anyone in or skips a
  /// step: the router still waits for the session and applies every
  /// redirect rule (onboarding, sign-in, account status) afterwards.
  void _finish() {
    if (!mounted) return;
    ref.read(splashDoneProvider.notifier).finish();
    // Still here shortly after finishing means the session is still being
    // restored: show that the app is working.
    _hold = Timer(const Duration(milliseconds: 400), () {
      if (mounted) setState(() => _waiting = true);
    });
  }

  void _skip() {
    if (_reduced || _c.isCompleted || _c.value > 0.9) return;
    _c.animateTo(
      1,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  @override
  void dispose() {
    _hold?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_replay) {
      return const Scaffold(
        backgroundColor: ZyvoColors.white,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ZyvoWordmark(),
              SizedBox(height: Spacing.xl),
              SizedBox.square(
                dimension: 28,
                child: CircularProgressIndicator(strokeWidth: 3),
              ),
            ],
          ),
        ),
      );
    }
    return Scaffold(
      backgroundColor: ZyvoColors.white,
      body: Semantics(
        label: 'Zyvo. Expect Extraordinary. Loading.',
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _skip,
          child: Stack(
            children: [
              AnimatedBuilder(
                animation: _c,
                builder: (context, _) => _Scene(t: _c.value),
              ),
              if (_waiting)
                const Positioned(
                  left: 0,
                  right: 0,
                  top: 56,
                  child: Center(
                    child: SizedBox.square(
                      dimension: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

double _seg(double t, double a, double b, [Curve curve = Curves.easeInOut]) =>
    curve.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

class _Scene extends StatelessWidget {
  const _Scene({required this.t});

  /// Normalised time 0..1 (1 = 3.0 s in the full version).
  final double t;

  @override
  Widget build(BuildContext context) {
    // Stage values.
    final glide = _seg(t, 0.06, 0.2, Curves.easeInOutCubic);
    final taglineIn = _seg(t, 0.12, 0.22, Curves.easeOutCubic);
    final wavesIn = _seg(t, 0.04, 0.24, Curves.easeOutCubic);
    final giftIn = _seg(t, 0.1, 0.24, Curves.easeOutBack);
    final turn = _seg(t, 0.167, 0.4, Curves.easeInOutCubic);
    final untie = _seg(t, 0.4, 0.6);
    final open = _seg(t, 0.6, 0.72, Curves.easeOutCubic);
    final reveal = _seg(t, 0.64, 0.83, Curves.easeOutCubic);
    final fade = _seg(t, 0.86, 1.0);

    final float = math.sin(t * math.pi * 3) * 6 * (1 - open);
    final yaw = -2.2 + turn * 1.75 + untie * 0.15; // ends at about -0.3
    final pitch = -0.38 + math.sin(turn * math.pi) * 0.12;

    return LayoutBuilder(
      builder: (context, c) {
        final h = c.maxHeight, w = c.maxWidth;
        // The wordmark starts where the native splash drew it (centre of
        // the screen) and glides up to the storyboard position.
        const markSize = 56.0;
        final markTop = Tween(
          begin: h / 2 - markSize / 2,
          end: h * 0.16,
        ).transform(glide);
        final taglineBottom = h * 0.16 + markSize + 34;

        // GiftBox draws the box at about a third of its canvas, standing on
        // a floor line at 56% of the canvas height.
        final giftSize = math.min(w * 0.98, 420.0);
        final floorY = h * 0.63;
        final stageTop = floorY - giftSize * 0.56;
        final centreX = w / 2;
        final opening = Offset(centreX, stageTop + giftSize * 0.33);
        final wavesHeight = math.min(h * 0.24, 220.0);

        return Stack(
          children: [
            // Layered blush and maroon waves along the bottom.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Opacity(
                opacity: 1 - 0.25 * fade,
                child: BrandWaves(progress: wavesIn, height: wavesHeight),
              ),
            ),

            // Soft blush glow behind the gift.
            Positioned(
              left: centreX - giftSize * 0.45,
              top: floorY - giftSize * 0.7,
              child: Opacity(
                opacity: 0.8 * giftIn.clamp(0.0, 1.0),
                child: _Blob(size: giftSize * 0.9, color: ZyvoColors.blush),
              ),
            ),

            // Brand.
            Positioned(
              left: 0,
              right: 0,
              top: markTop,
              child: Column(
                children: [
                  const ZyvoWordmark(size: markSize),
                  const SizedBox(height: Spacing.m),
                  Opacity(
                    opacity: taglineIn,
                    child: Transform.translate(
                      offset: Offset(0, 8 * (1 - taglineIn)),
                      child: const ZyvoTagline(fontSize: 17),
                    ),
                  ),
                ],
              ),
            ),

            // Light and confetti behind the floating objects; never above
            // the tagline.
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _Celebration(
                    origin: opening,
                    progress: reveal,
                    fade: fade,
                    scale: giftSize * 0.55,
                    ceiling: taglineBottom + 12,
                  ),
                ),
              ),
            ),

            // The gift with its orbit ring.
            Positioned(
              left: centreX - giftSize / 2,
              top: stageTop + float,
              child: Transform.scale(
                scale: 0.55 + 0.45 * giftIn,
                child: Opacity(
                  opacity: giftIn.clamp(0.0, 1.0),
                  child: OrbitRing(
                    widthFactor: 0.62 + 0.04 * open,
                    heightFactor: 0.2,
                    yOffset: 0.08,
                    tilt: -0.18 + 0.1 * turn,
                    child: GiftBox(
                      size: giftSize,
                      yaw: yaw,
                      pitch: pitch,
                      ribbon: 1 - _seg(t, 0.45, 0.6),
                      bow: 1 - _seg(t, 0.52, 0.62),
                      bowLoosen: untie,
                      // The lid lifts away and tilts back, floating above.
                      lidAngle: open * 0.12,
                      lidLift: open * 0.5,
                      glow: open * (1 - 0.4 * fade),
                    ),
                  ),
                ),
              ),
            ),

            // Objects rising from the box (illustrative, not prizes won).
            ..._risers(opening, giftSize, reveal, fade),
          ],
        );
      },
    );
  }

  List<Widget> _risers(
    Offset opening,
    double giftSize,
    double reveal,
    double fade,
  ) {
    if (reveal <= 0) return const [];
    final items = <({Widget child, Offset target, double size, double delay})>[
      (
        child: const PrizeArt(kind: PrizeKind.phone, shadow: false),
        target: const Offset(-0.3, -0.4),
        size: 0.24,
        delay: 0.0,
      ),
      (
        child: const PrizeArt(kind: PrizeKind.headphones, shadow: false),
        target: const Offset(0.3, -0.42),
        size: 0.26,
        delay: 0.08,
      ),
      (
        child: const GiftBox(yaw: -0.8, size: 120),
        target: const Offset(-0.38, -0.06),
        size: 0.19,
        delay: 0.16,
      ),
      (
        child: const GiftBox(yaw: -0.2, size: 120),
        target: const Offset(0.39, -0.12),
        size: 0.16,
        delay: 0.22,
      ),
    ];
    return [
      for (final (i, it) in items.indexed)
        () {
          final p = ((reveal - it.delay) / (1 - it.delay)).clamp(0.0, 1.0);
          final e = Curves.easeOutBack.transform(p);
          final size = giftSize * it.size;
          final bob = math.sin((reveal * 2 + i * 0.3) * math.pi) * 4 * p;
          final pos =
              opening +
              Offset(
                it.target.dx * giftSize * e,
                it.target.dy * giftSize * e + bob,
              );
          return Positioned(
            left: pos.dx - size / 2,
            top: pos.dy - size / 2,
            child: Opacity(
              opacity: (p * 1.6).clamp(0.0, 1.0) * (1 - 0.15 * fade),
              child: Transform.scale(
                scale: 0.3 + 0.7 * e,
                child: SizedBox.square(
                  dimension: size,
                  child: FittedBox(
                    child: SizedBox.square(dimension: 120, child: it.child),
                  ),
                ),
              ),
            ),
          );
        }(),
    ];
  }
}

class _Blob extends StatelessWidget {
  const _Blob({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
    ),
  );
}

/// Paper confetti and sparkles from the opening. Restrained pastel colours,
/// no flashing; everything fades out before the app continues.
class _Celebration extends CustomPainter {
  _Celebration({
    required this.origin,
    required this.progress,
    required this.fade,
    required this.scale,
    this.ceiling = 0,
  });

  final Offset origin;
  final double progress;
  final double fade;
  final double scale;

  /// Nothing is drawn above this line (keeps the brand area clear).
  final double ceiling;

  double _belowCeiling(double y) => ((y - ceiling) / 24).clamp(0.0, 1.0);

  static final _pieces = () {
    final r = math.Random(7);
    const colors = [
      ZyvoColors.maroon,
      ZyvoColors.sageDeep,
      ZyvoColors.mutedBlush,
      ZyvoColors.lavender,
      ZyvoColors.champagne,
      ZyvoColors.maroonSoft,
    ];
    return List.generate(46, (i) {
      final angle = -math.pi / 2 + (r.nextDouble() - 0.5) * math.pi * 1.1;
      final speed = 0.9 + r.nextDouble() * 1.1;
      return (
        vx: math.cos(angle) * speed,
        vy: math.sin(angle) * speed,
        spin: (r.nextDouble() - 0.5) * 10,
        color: colors[i % colors.length],
        w: 0.025 + r.nextDouble() * 0.025,
        h: 0.012 + r.nextDouble() * 0.012,
        round: r.nextDouble() < 0.25,
        delay: r.nextDouble() * 0.25,
      );
    });
  }();

  static const _stars = [
    Offset(-1.05, -0.95),
    Offset(1.0, -1.1),
    Offset(-0.3, -1.35),
    Offset(0.35, -1.25),
    Offset(-1.2, -0.45),
    Offset(1.15, -0.5),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final alphaAll = 1 - fade;

    for (final p in _pieces) {
      final t = ((progress - p.delay) / (1 - p.delay)).clamp(0.0, 1.0);
      if (t <= 0) continue;
      final d = scale * 0.95;
      final x = origin.dx + p.vx * t * d;
      final y = origin.dy + p.vy * t * d + 0.9 * t * t * d;
      final a = (t < 0.15 ? t / 0.15 : 1.0) * alphaAll * _belowCeiling(y);
      if (a <= 0) continue;
      final paint = Paint()..color = p.color.withValues(alpha: 0.9 * a);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.spin * t);
      // Paper flutter: the piece narrows as it turns.
      final flutter = 0.35 + 0.65 * math.cos(p.spin * t * 1.7).abs();
      if (p.round) {
        canvas.drawCircle(Offset.zero, p.h * scale * 0.6, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: p.w * scale,
              height: p.h * scale * flutter,
            ),
            const Radius.circular(1.5),
          ),
          paint,
        );
      }
      canvas.restore();
    }

    for (final (i, s) in _stars.indexed) {
      final appear = ((progress - 0.15 - i * 0.06) / 0.3).clamp(0.0, 1.0);
      if (appear <= 0) continue;
      final twinkle = 0.75 + 0.25 * math.sin((progress * 6 + i) * math.pi);
      final r = scale * 0.045 * appear * twinkle;
      final at = origin + Offset(s.dx * scale, s.dy * scale * 0.9);
      _star(
        canvas,
        at,
        r,
        (i.isEven ? ZyvoColors.maroon : const Color(0xFFD9B26F)).withValues(
          alpha: 0.85 * appear * alphaAll * _belowCeiling(at.dy),
        ),
      );
    }

    // Glitter: tiny warm points drifting up out of the light and twinkling.
    for (final g in _glitter) {
      final t = ((progress - g.delay) / (1 - g.delay)).clamp(0.0, 1.0);
      if (t <= 0) continue;
      final at = origin + Offset(g.x * scale, -g.rise * t * scale);
      final twinkle = 0.5 + 0.5 * math.sin((progress * 9 + g.phase) * math.pi);
      final a =
          alphaAll * twinkle * math.sin(t * math.pi) * _belowCeiling(at.dy);
      if (a <= 0.02) continue;
      canvas.drawCircle(
        at,
        g.r * scale,
        Paint()
          ..color = const Color(0xFFFFF3D6).withValues(alpha: a)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2),
      );
      canvas.drawCircle(
        at,
        g.r * scale * 0.45,
        Paint()..color = Colors.white.withValues(alpha: a),
      );
    }
  }

  static final _glitter = () {
    final r = math.Random(11);
    return List.generate(
      28,
      (_) => (
        x: (r.nextDouble() - 0.5) * 1.3,
        rise: 0.4 + r.nextDouble() * 1.1,
        r: 0.008 + r.nextDouble() * 0.012,
        phase: r.nextDouble() * 2,
        delay: r.nextDouble() * 0.4,
      ),
    );
  }();

  void _star(Canvas canvas, Offset c, double r, Color color) {
    final path = Path();
    for (var k = 0; k < 8; k++) {
      final radius = k.isEven ? r : r * 0.32;
      final a = k * math.pi / 4 - math.pi / 2;
      final p = c + Offset(math.cos(a) * radius, math.sin(a) * radius);
      k == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(path..close(), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_Celebration old) =>
      old.progress != progress ||
      old.fade != fade ||
      old.origin != origin ||
      old.scale != scale ||
      old.ceiling != ceiling;
}
