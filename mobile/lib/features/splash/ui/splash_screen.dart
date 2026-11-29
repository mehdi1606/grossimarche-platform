import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../core/theme.dart';

/// The first two and a half seconds of the app: the basket draws itself, fills with gold, and
/// throws off a handful of sparks.
///
/// Three beats, in the order a sign-painter would work: the white outline is pulled upward out
/// of nothing, the gold mark settles into it, then the whole thing catches the light. They
/// overlap deliberately - the gold starts before the outline has finished - because three
/// strictly separate stages read as three waits, and this one has to be over before a buyer
/// taps again.
///
/// The two layers are the real app icon, split into its white and gold parts at build time
/// (assets/icon/logo_outline.png and logo_mark.png), so nothing here is a redrawing of the
/// logo that could drift from it later.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.onFinished});

  /// Called once, when the animation is over. The app decides what to show next: the shop for
  /// somebody already signed in, the sign-in screen otherwise.
  final VoidCallback onFinished;

  /// How long the whole thing lasts. A launch animation is a cost paid by every customer at
  /// every start, so it is kept to the length of a glance - change this one number to retime
  /// the entire sequence; every beat below is a fraction of it.
  static const duration = Duration(milliseconds: 2400);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: SplashScreen.duration,
  );

  /// The beats, as fractions of the whole. Written as named curves rather than magic numbers
  /// scattered through build(), so the rhythm can be read in one place.
  late final Animation<double> _outline = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.02, 0.46, curve: Curves.easeOutCubic),
  );

  late final Animation<double> _gold = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.34, 0.64, curve: Curves.easeOutCubic),
  );

  late final Animation<double> _sparks = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.44, 1, curve: Curves.easeOut),
  );

  /// The last breath: everything eases up a hair, the way a stamp lifts off paper.
  late final Animation<double> _settle = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.58, 0.9, curve: Curves.easeOutBack),
  );

  late final List<_Spark> _spec = _Spark.scatter(22);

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
    // Somebody who has asked their phone to stop animating things is not asking for a logo
    // that draws itself. Show the finished mark, hold it for a moment so the launch does not
    // flicker, and move on.
    if (MediaQuery.disableAnimationsOf(context) && _controller.isAnimating) {
      _controller.duration = const Duration(milliseconds: 500);
      _controller.value = 0.62;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Big enough to be the subject of the screen, never so big it crowds a small phone.
    final side = math.min(MediaQuery.sizeOf(context).width * 0.46, 220.0);

    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          // The centre is the icon's own green, the same colour the Android window is painted
          // before Flutter starts - so the hand-over from the system to the app is invisible.
          gradient: RadialGradient(
            center: Alignment(0, -0.08),
            radius: 0.95,
            colors: [AppTheme.logoGreen, AppTheme.forest900],
          ),
        ),
        child: Center(
          child: Semantics(
            label: 'Market Food',
            child: SizedBox(
              width: side * 1.9,
              height: side * 1.9,
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) => Stack(
                  alignment: Alignment.center,
                  children: [
                    // Sparks live behind the mark: in front they would read as dirt on the logo.
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _SparkPainter(
                          sparks: _spec,
                          progress: _sparks.value,
                          logoRadius: side * 0.5,
                        ),
                      ),
                    ),
                    Transform.scale(
                      scale: 0.94 + 0.06 * _settle.value,
                      child: SizedBox(
                        width: side,
                        height: side,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            _DrawnOutline(progress: _outline.value),
                            Opacity(
                              opacity: _gold.value,
                              child: Transform.scale(
                                scale: 0.88 + 0.12 * _gold.value,
                                child: Image.asset(
                                  'assets/icon/logo_mark.png',
                                  filterQuality: FilterQuality.medium,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The white basket, revealed from the bottom up, with the light running ahead of it.
///
/// The reveal is a gradient mask rather than a clip: a hard edge climbing the screen looks like
/// a window blind, while a short fade at the top of the mask looks like a line being drawn. The
/// blurred copy underneath is what makes the moving edge glow.
class _DrawnOutline extends StatelessWidget {
  const _DrawnOutline({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    // A little past 1 at the end, so the softened top edge clears the artwork completely.
    final edge = progress * 1.12;

    Widget masked(Widget child) => ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) => LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        colors: const [Colors.white, Colors.white, Colors.transparent],
        stops: [0, (edge - 0.1).clamp(0.0, 1.0), edge.clamp(0.0, 1.0)],
      ).createShader(bounds),
      child: child,
    );

    const image = Image(
      image: AssetImage('assets/icon/logo_outline.png'),
      filterQuality: FilterQuality.medium,
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        // The glow: the same shape, blurred and dimmed, strongest while the line is moving.
        Opacity(
          opacity: 0.55 * (1 - progress) + 0.12,
          child: ImageFiltered(
            imageFilter: ui.ImageFilter.blur(sigmaX: 9, sigmaY: 9),
            child: masked(image),
          ),
        ),
        masked(image),
      ],
    );
  }
}

/// One gold speck thrown off the mark.
class _Spark {
  const _Spark({
    required this.angle,
    required this.distance,
    required this.size,
    required this.delay,
    required this.drift,
  });

  /// A fixed seed: the sparks must fall the same way at every launch. A different scatter each
  /// time reads as a glitch on a screen the customer sees twenty times a day.
  static List<_Spark> scatter(int count) {
    final random = math.Random(20251129);
    return List.generate(count, (i) {
      // Biased to the upper half - sparks rise, they do not rain.
      final angle = -math.pi * 0.95 + random.nextDouble() * math.pi * 1.9;
      return _Spark(
        angle: angle,
        distance: 0.62 + random.nextDouble() * 0.78,
        size: 1.6 + random.nextDouble() * 2.6,
        delay: random.nextDouble() * 0.45,
        drift: (random.nextDouble() - 0.5) * 0.5,
      );
    });
  }

  final double angle;
  final double distance;
  final double size;
  final double delay;
  final double drift;
}

class _SparkPainter extends CustomPainter {
  const _SparkPainter({
    required this.sparks,
    required this.progress,
    required this.logoRadius,
  });

  final List<_Spark> sparks;
  final double progress;
  final double logoRadius;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final centre = Offset(size.width / 2, size.height / 2);
    final paint = Paint()..style = PaintingStyle.fill;

    for (final spark in sparks) {
      // Each spark has its own start, so they leave the mark in a ripple rather than together.
      final t = ((progress - spark.delay) / (1 - spark.delay)).clamp(0.0, 1.0);
      if (t <= 0) continue;

      // Out fast, then slower - a thrown spark loses speed.
      final travel = Curves.easeOutCubic.transform(t);
      final radius = logoRadius * (0.75 + spark.distance * travel);
      final angle = spark.angle + spark.drift * travel;

      // Bright almost at once, then gone: the fade is the whole effect.
      final opacity = t < 0.18
          ? t / 0.18
          : (1 - ((t - 0.18) / 0.82)) * (1 - 0.35 * travel);
      if (opacity <= 0.01) continue;

      final at =
          centre +
          Offset(
            math.cos(angle) * radius,
            // Everything drifts upward as it travels, against the circle's own path.
            math.sin(angle) * radius - logoRadius * 0.28 * travel,
          );

      paint.color = Color.lerp(
        AppTheme.brassLight,
        AppTheme.brass,
        travel,
      )!.withValues(alpha: opacity.clamp(0.0, 1.0));
      canvas.drawCircle(at, spark.size * (1 - 0.35 * travel), paint);
    }
  }

  @override
  bool shouldRepaint(_SparkPainter old) => old.progress != progress;
}
