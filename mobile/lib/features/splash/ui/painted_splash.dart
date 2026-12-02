import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import 'basket_painter.dart';

/// The launch animation, drawn rather than played: a basket sketches itself, the shopping
/// lands in it, ribbons of gold light gather and collapse into the mark.
///
/// This is the fallback. [SplashScreen] plays the rendered sequence; if that file will not
/// decode on a device - an old codec, a corrupt install - this runs instead, and a customer
/// sees a launch animation either way rather than a black screen.
///
/// Painted here, frame by frame, rather than played from a file. The reference was a rendered
/// 3D piece; this is not a copy of it but the same idea in the only terms a phone can draw
/// cheaply - light, motion and the real logo. Nothing is decoded, nothing is streamed, the
/// whole thing costs one PNG and some arithmetic, and it is the right shape on every screen
/// because it is drawn to the screen rather than cropped to fit it.
class PaintedSplash extends StatefulWidget {
  const PaintedSplash({super.key, required this.onFinished});

  /// Called once, when the animation is over. The app decides what to show next: the shop for
  /// somebody already signed in, the sign-in screen otherwise.
  final VoidCallback onFinished;

  /// A launch animation is a cost paid by every customer at every start. This one number sets
  /// the whole sequence; every beat below is a fraction of it.
  static const duration = Duration(milliseconds: 3000);

  @override
  State<PaintedSplash> createState() => _PaintedSplashState();
}

class _PaintedSplashState extends State<PaintedSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: PaintedSplash.duration,
  );

  /// The beats, as fractions of the whole, named so the rhythm can be read in one place.
  ///
  /// They overlap on purpose: the logo starts arriving before the light has finished
  /// collapsing, and the sparks are already flying when it lands. Three strictly separate
  /// stages read as three waits.
  /// The basket sketches itself.
  late final _sketch = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.02, 0.20, curve: Curves.easeInOut),
  );

  /// The shopping drops into it, one piece at a time.
  late final _fill = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.14, 0.50, curve: Curves.linear),
  );

  /// Basket and shopping give way to the light that replaces them.
  late final _dissolve = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.50, 0.62, curve: Curves.easeIn),
  );

  late final _light = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.42, 0.78, curve: Curves.easeInOut),
  );
  late final _flash = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.64, 0.84, curve: Curves.easeOut),
  );
  late final _mark = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.66, 0.88, curve: Curves.easeOutBack),
  );
  late final _sparks = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.62, 1, curve: Curves.easeOut),
  );

  late final List<_Spark> _scatter = _Spark.scatter(46);
  late final List<_Ribbon> _ribbons = _Ribbon.three();

  bool _announced = false;

  @override
  void initState() {
    super.initState();
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed && !_announced) {
        _announced = true;
        widget.onFinished();
      }
    });
    _controller.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Somebody who has asked their phone to stop animating things is not asking for a
    // three-second launch. Jump to the finished mark and hold it briefly.
    if (MediaQuery.disableAnimationsOf(context) && _controller.isAnimating) {
      _controller
        ..duration = const Duration(milliseconds: 600)
        ..value = 0.8;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final side = math.min(width * 0.46, 230.0);

    return Scaffold(
      backgroundColor: AppTheme.splashTop,
      body: Semantics(
        label: 'Market Food',
        child: DecoratedBox(
          // Lighter where the light gathers, darker at the corners - the depth the render has,
          // for the price of a gradient.
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -0.05),
              radius: 0.92,
              colors: [AppTheme.splashGlow, AppTheme.splashTop],
            ),
          ),
          // Tight constraints, so the stack below fills the screen. Without them it sizes
          // itself to its only unpositioned child - the mark - and the gradient, the light
          // and the sparks are all confined to a small square in the corner.
          child: SizedBox.expand(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) => Stack(
                alignment: Alignment.center,
                children: [
                  // The light and the sparks are behind the mark: in front they would read
                  // as dirt on the logo.
                  // Its own layer: the light repaints on every frame, the logo above it does
                  // not have to be rasterised again each time because of that.
                  Positioned.fill(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: _LightPainter(
                          ribbons: _ribbons,
                          sparks: _scatter,
                          light: _light.value,
                          flash: _flash.value,
                          spark: _sparks.value,
                          sketch: _sketch.value,
                          fill: _fill.value,
                          scene: 1 - _dissolve.value,
                          side: side * 1.25,
                          radius: side * 0.95,
                        ),
                      ),
                    ),
                  ),
                  Opacity(
                    opacity: _mark.value.clamp(0.0, 1.0),
                    child: Transform.scale(
                      // Overshoots a hair and settles, the way a stamp lifts off paper.
                      scale: 0.74 + 0.26 * _mark.value,
                      child: _Mark(side: side, glow: _flash.value),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The logo, with its own light behind it.
class _Mark extends StatelessWidget {
  const _Mark({required this.side, required this.glow});

  final double side;
  final double glow;

  @override
  Widget build(BuildContext context) {
    const image = Image(
      image: AssetImage('assets/icon/logo_full.png'),
      filterQuality: FilterQuality.medium,
    );

    return SizedBox(
      width: side,
      height: side,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // The halo is painted, not blurred. An ImageFiltered copy of the logo looked the
          // same and cost a full-image blur on every single frame, which is what made the
          // animation stutter the moment the light arrived.
          CustomPaint(painter: _HaloPainter(glow: glow)),
          image,
        ],
      ),
    );
  }
}

class _HaloPainter extends CustomPainter {
  const _HaloPainter({required this.glow});

  final double glow;

  @override
  void paint(Canvas canvas, Size size) {
    final strength = 0.18 + 0.55 * glow * (1 - glow) * 4;
    if (strength <= 0.01) return;
    final centre = size.center(Offset.zero);
    final r = size.shortestSide * 0.78;
    canvas.drawCircle(
      centre,
      r,
      Paint()
        ..shader = ui.Gradient.radial(
          centre,
          r,
          [
            Colors.white.withValues(alpha: 0.5 * strength),
            AppTheme.brassLight.withValues(alpha: 0.22 * strength),
            const Color(0x00000000),
          ],
          const [0, 0.45, 1],
        ),
    );
  }

  @override
  bool shouldRepaint(_HaloPainter old) => old.glow != glow;
}

/// One loop of light: an ellipse seen at an angle, drawn as a comet rather than a ring.
class _Ribbon {
  const _Ribbon({
    required this.tilt,
    required this.lean,
    required this.spin,
    required this.phase,
    required this.sweep,
    required this.width,
  });

  /// Three of them, crossing at different angles - the figure the render's light traces.
  static List<_Ribbon> three() => const [
    _Ribbon(tilt: 0.34, lean: -0.5, spin: 2.6, phase: 0, sweep: 3.1, width: 7),
    _Ribbon(
      tilt: 0.52,
      lean: 0.9,
      spin: -2.1,
      phase: 1.9,
      sweep: 2.7,
      width: 5.5,
    ),
    _Ribbon(
      tilt: 0.24,
      lean: 2.2,
      spin: 1.7,
      phase: 3.6,
      sweep: 3.4,
      width: 4.5,
    ),
    _Ribbon(
      tilt: 0.62,
      lean: -1.7,
      spin: -1.4,
      phase: 5.1,
      sweep: 2.4,
      width: 3.5,
    ),
    _Ribbon(
      tilt: 0.16,
      lean: 0.35,
      spin: 3.1,
      phase: 2.7,
      sweep: 2.0,
      width: 3,
    ),
  ];

  /// How flat the ellipse is: 1 would be a circle seen face on.
  final double tilt;

  /// The angle the whole ellipse is turned to in the plane of the screen.
  final double lean;

  /// Turns per unit of the beat, signed - two one way, one the other, so they cross.
  final double spin;
  final double phase;

  /// How much of the ellipse the comet covers, in radians.
  final double sweep;
  final double width;
}

/// One gold speck thrown off the mark.
class _Spark {
  const _Spark({
    required this.angle,
    required this.distance,
    required this.size,
    required this.delay,
    required this.drift,
    required this.twinkle,
  });

  /// A fixed seed: the sparks must fall the same way at every launch. A different scatter
  /// each time reads as a glitch on a screen a customer sees twenty times a day.
  static List<_Spark> scatter(int count) {
    final random = math.Random(20261129);
    return List.generate(count, (_) {
      return _Spark(
        // Biased upward - sparks rise, they do not rain.
        angle: -math.pi * 0.95 + random.nextDouble() * math.pi * 1.9,
        distance: 0.55 + random.nextDouble() * 0.95,
        size: 1.2 + random.nextDouble() * 2.4,
        delay: random.nextDouble() * 0.5,
        drift: (random.nextDouble() - 0.5) * 0.6,
        twinkle: random.nextDouble() * math.pi * 2,
      );
    });
  }

  final double angle;
  final double distance;
  final double size;
  final double delay;
  final double drift;
  final double twinkle;
}

class _LightPainter extends CustomPainter {
  const _LightPainter({
    required this.ribbons,
    required this.sparks,
    required this.light,
    required this.flash,
    required this.spark,
    required this.sketch,
    required this.fill,
    required this.scene,
    required this.side,
    required this.radius,
  });

  final List<_Ribbon> ribbons;
  final List<_Spark> sparks;

  /// 0 before the light gathers, 1 once it has collapsed into the mark.
  final double light;
  final double flash;
  final double spark;

  /// How much of the basket is drawn, how much of the shopping has landed, and how much of
  /// that first scene is still there - it fades as the light takes over.
  final double sketch;
  final double fill;
  final double scene;

  /// The size of the basket scene, and the reach of the light around it.
  final double side;
  final double radius;

  /// The comet is drawn as a run of short arcs, each dimmer and thinner than the one ahead of
  /// it. A sweep gradient would be one call instead of twelve, but it has to be rotated into
  /// place with a matrix for every ribbon on every frame, and twelve arcs are cheaper than
  /// that and far easier to read.
  static const _segments = 10;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = Offset(size.width / 2, size.height / 2);

    // The opening scene: a basket drawing itself, filling, then giving way.
    if (scene > 0.01 && sketch > 0) {
      canvas.save();
      canvas.translate(centre.dx, centre.dy);
      paintFloor(canvas, side, scene * 0.9);
      BasketScene.paintBasket(canvas, side, sketch, scene);
      paintGoods(canvas, side, fill, scene);
      canvas.restore();
    }

    if (light > 0 && light < 1) _paintRibbons(canvas, centre);
    if (flash > 0) _paintFlash(canvas, centre);
    if (spark > 0) _paintSparks(canvas, centre);
  }

  void _paintRibbons(Canvas canvas, Offset centre) {
    // Out, then in: the loops swell to their widest halfway through, then collapse onto the
    // point where the mark is about to appear.
    final grow = Curves.easeOutCubic.transform(math.min(light * 1.8, 1.0));
    final pull = Curves.easeInCubic.transform(
      ((light - 0.55) / 0.45).clamp(0.0, 1.0),
    );
    final r = radius * (0.22 + 0.82 * grow) * (1 - 0.92 * pull);
    // In at the start, out as they are swallowed.
    final fade =
        math.min(light / 0.18, 1.0) * (1 - Curves.easeIn.transform(pull));
    if (fade <= 0.01 || r <= 1) return;

    for (final ribbon in ribbons) {
      canvas.save();
      canvas.translate(centre.dx, centre.dy);
      canvas.rotate(ribbon.lean);
      // The squash is what turns a circle into an ellipse seen from the side.
      canvas.scale(1, ribbon.tilt);

      final head = ribbon.phase + ribbon.spin * light * math.pi * 2;
      final rect = Rect.fromCircle(center: Offset.zero, radius: r);
      final step = ribbon.sweep / _segments;

      // Three passes: a wide faint one for the spill of light, a middle one, then the
      // bright core. Layered strokes look like a glow and cost nothing - a MaskFilter on
      // each of eighty segments meant eighty blur passes a frame, and the phone could not
      // keep up with it.
      const passes = [
        (width: 3.4, alpha: 0.10),
        (width: 1.9, alpha: 0.20),
        (width: 1.0, alpha: 1.00),
      ];

      for (final pass in passes) {
        for (var i = 0; i < _segments; i++) {
          // 1 at the head, 0 at the tail.
          final along = 1 - i / _segments;
          final paint = Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = ribbon.width * pass.width * (0.3 + 0.7 * along)
            // Gold for most of its length, whitening only at the very head - a trail of
            // light rather than a white wire.
            ..color = Color.lerp(
              AppTheme.brass,
              Colors.white,
              along * along * along,
            )!.withValues(alpha: fade * pass.alpha * (0.25 + 0.75 * along));
          canvas.drawArc(rect, head - step * (i + 1), step, false, paint);
        }
      }
      canvas.restore();
    }
  }

  /// The moment the light becomes the mark: a short burst, gone before it is noticed.
  void _paintFlash(Canvas canvas, Offset centre) {
    final strength =
        flash * (1 - flash) * 4; // peaks in the middle, zero at both ends
    if (strength <= 0.01) return;
    final r = radius * (0.5 + 1.4 * flash);
    canvas.drawCircle(
      centre,
      r,
      Paint()
        ..shader = ui.Gradient.radial(
          centre,
          r,
          [
            Colors.white.withValues(alpha: 0.42 * strength),
            AppTheme.brassLight.withValues(alpha: 0.18 * strength),
            const Color(0x00000000),
          ],
          const [0, 0.35, 1],
        ),
    );
  }

  void _paintSparks(Canvas canvas, Offset centre) {
    final paint = Paint()..style = PaintingStyle.fill;

    for (final s in sparks) {
      final t = ((spark - s.delay) / (1 - s.delay)).clamp(0.0, 1.0);
      if (t <= 0) continue;

      // Out fast, then slower - a thrown spark loses speed.
      final travel = Curves.easeOutCubic.transform(t);
      final r = radius * (0.30 + s.distance * travel);
      final angle = s.angle + s.drift * travel;

      // Bright almost at once, then gone: the fade is the whole effect. The twinkle keeps
      // them from dying as one flat sheet.
      final shimmer = 0.75 + 0.25 * math.sin(s.twinkle + t * 9);
      final opacity =
          (t < 0.16 ? t / 0.16 : 1 - (t - 0.16) / 0.84) * shimmer * 0.95;
      if (opacity <= 0.02) continue;

      final at =
          centre +
          Offset(
            math.cos(angle) * r,
            // Everything drifts upward as it travels, against the circle's own path.
            math.sin(angle) * r - radius * 0.3 * travel,
          );

      final colour = Color.lerp(Colors.white, AppTheme.brass, travel)!;
      final size = s.size * (1 - 0.3 * travel);
      // Two flat circles rather than one blurred one: the soft edge is the faint outer disc.
      canvas
        ..drawCircle(
          at,
          size * 2.2,
          paint
            ..color = colour.withValues(alpha: opacity.clamp(0.0, 1.0) * 0.22),
        )
        ..drawCircle(
          at,
          size,
          paint..color = colour.withValues(alpha: opacity.clamp(0.0, 1.0)),
        );
    }
  }

  @override
  bool shouldRepaint(_LightPainter old) =>
      old.light != light ||
      old.flash != flash ||
      old.spark != spark ||
      old.sketch != sketch ||
      old.fill != fill ||
      old.scene != scene;
}
