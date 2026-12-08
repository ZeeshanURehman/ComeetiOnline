import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/storage/preferences.dart';
import '../../core/theme/app_theme.dart';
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
    _c.forward().whenComplete(_finish);
  }

  void _finish() {
    if (mounted) ref.read(splashDoneProvider.notifier).finish();
  }

  void _skip() {
    if (_reduced || _c.value > 0.9) return;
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
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) => _Scene(t: _c.value),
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
    final markOut = _seg(t, 0.0, 0.12);
    final brandIn = _seg(t, 0.03, 0.17, Curves.easeOutCubic);
    final giftIn = _seg(t, 0.05, 0.2, Curves.easeOutBack);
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
        // GiftBox draws the box at about a third of its canvas, standing on
        // a floor line at 56% of the canvas height.
        final giftSize = math.min(c.maxWidth * 1.05, 440.0);
        final floorY = c.maxHeight * 0.66;
        final stageTop = floorY - giftSize * 0.56;
        final centreX = c.maxWidth / 2;
        final opening = Offset(centreX, stageTop + giftSize * 0.3);
        final stage = math.min(c.maxWidth * 0.78, 340.0);

        return Stack(
          children: [
            // Soft decorative shapes (maroon and sage), very subtle.
            Positioned(
              left: -c.maxWidth * 0.25,
              top: c.maxHeight * 0.55,
              child: Opacity(
                opacity: 0.55 * brandIn,
                child: _Blob(size: c.maxWidth * 0.7, color: ZyvoColors.sage),
              ),
            ),
            Positioned(
              right: -c.maxWidth * 0.2,
              top: c.maxHeight * 0.08,
              child: Opacity(
                opacity: 0.6 * brandIn,
                child: _Blob(size: c.maxWidth * 0.45, color: ZyvoColors.blush),
              ),
            ),

            // Sage stage behind the gift, so the white box reads on white.
            Positioned(
              left: centreX - stage / 2,
              top: floorY - stage * 0.62,
              child: Opacity(
                opacity: giftIn.clamp(0.0, 1.0) * (1 - 0.3 * fade),
                child: Transform.scale(
                  scale: 0.7 + 0.3 * giftIn,
                  child: Container(
                    width: stage,
                    height: stage,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [ZyvoColors.sage, Color(0xFFEAF2EB)],
                        stops: [0.55, 1],
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // Brand.
            Positioned(
              left: 0,
              right: 0,
              top: c.maxHeight * 0.1,
              child: Opacity(
                opacity: brandIn,
                child: Transform.translate(
                  offset: Offset(0, 12 * (1 - brandIn)),
                  child: const Column(
                    children: [
                      ZyvoWordmark(size: 48),
                      SizedBox(height: Spacing.s),
                      ZyvoTagline(fontSize: 16),
                    ],
                  ),
                ),
              ),
            ),

            // Light and confetti behind the floating objects.
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _Celebration(
                    origin: opening,
                    progress: reveal,
                    fade: fade,
                    scale: giftSize * 0.55,
                  ),
                ),
              ),
            ),

            // The gift.
            Positioned(
              left: centreX - giftSize / 2,
              top: stageTop + float,
              child: Transform.scale(
                scale: 0.55 + 0.45 * giftIn,
                child: Opacity(
                  opacity: giftIn.clamp(0.0, 1.0),
                  child: GiftBox(
                    size: giftSize,
                    yaw: yaw,
                    pitch: pitch,
                    ribbon: 1 - _seg(t, 0.45, 0.6),
                    bow: 1 - _seg(t, 0.52, 0.62),
                    bowLoosen: untie,
                    lidAngle: open * 1.8,
                    lidLift: open * 0.04,
                    glow: open * (1 - 0.4 * fade),
                  ),
                ),
              ),
            ),

            // Objects rising from the box (illustrative, not prizes won).
            ..._risers(opening, giftSize, reveal, fade),

            // Native splash badge handing over to the animated scene.
            if (markOut < 1)
              Positioned(
                left: c.maxWidth / 2 - 48,
                top: c.maxHeight / 2 - 48,
                child: Opacity(
                  opacity: 1 - markOut,
                  child: Transform.scale(
                    scale: 1 - 0.25 * markOut,
                    child: Image.asset(AppAssets.mark, width: 96, height: 96),
                  ),
                ),
              ),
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
        target: const Offset(-0.3, -0.42),
        size: 0.22,
        delay: 0.0,
      ),
      (
        child: const PrizeArt(kind: PrizeKind.headphones, shadow: false),
        target: const Offset(0.3, -0.46),
        size: 0.24,
        delay: 0.08,
      ),
      (
        child: const GiftBox(yaw: -0.8, size: 120),
        target: const Offset(-0.36, -0.08),
        size: 0.2,
        delay: 0.16,
      ),
      (
        child: const GiftBox(yaw: -0.2, size: 120),
        target: const Offset(0.37, -0.14),
        size: 0.17,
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
  });

  final Offset origin;
  final double progress;
  final double fade;
  final double scale;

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
      final a = (t < 0.15 ? t / 0.15 : 1.0) * alphaAll;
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
      _star(
        canvas,
        origin + Offset(s.dx * scale, s.dy * scale * 0.9),
        r,
        (i.isEven ? ZyvoColors.maroon : ZyvoColors.champagne).withValues(
          alpha: 0.85 * appear * alphaAll,
        ),
      );
    }
  }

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
      old.scale != scale;
}
