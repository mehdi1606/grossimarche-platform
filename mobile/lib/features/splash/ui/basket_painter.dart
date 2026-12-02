import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../core/theme.dart';

/// The first half of the launch: a shopping basket drawing itself, and the shopping landing
/// in it.
///
/// Line art, not a rendering. The reference is a photoreal 3D basket with real jars and
/// bottles falling into it, which is not a thing a phone draws on the fly - and an attempt at
/// it would land in the valley between "drawing" and "photograph" where everything looks
/// cheap. Drawn in the shop's own white and gold on its own green, it reads as the same idea,
/// deliberately.
///
/// Everything here is in units of [side]: one number changes the size of the whole scene.
class BasketScene {
  const BasketScene._();

  // The basket, as fractions of `side`. A hand basket: wider at the rim than at the base,
  // with a handle over the top.
  static const _rimY = -0.40;
  static const _baseY = 0.34;
  static const _rimHalf = 0.46;
  static const _baseHalf = 0.30;

  /// Where a wire sits across the basket at height [t] (0 at the rim, 1 at the base).
  static double _halfWidthAt(double t) => _rimHalf + (_baseHalf - _rimHalf) * t;

  /// The outline, the wires and the handle, as one path - so it can be drawn by length and
  /// appear to be sketched rather than switched on.
  static Path outline(double side) {
    final path = Path();
    double x(double v) => v * side;
    double y(double v) => v * side;

    // The body.
    path
      ..moveTo(x(-_rimHalf), y(_rimY))
      ..lineTo(x(-_baseHalf), y(_baseY))
      ..lineTo(x(_baseHalf), y(_baseY))
      ..lineTo(x(_rimHalf), y(_rimY));

    // The rim, drawn last of the body so the sketch closes the top.
    path
      ..moveTo(x(-_rimHalf), y(_rimY))
      ..lineTo(x(_rimHalf), y(_rimY));

    // Uprights.
    for (var i = 1; i <= 4; i++) {
      final f = i / 5;
      final topX = -_rimHalf + 2 * _rimHalf * f;
      final bottomX = -_baseHalf + 2 * _baseHalf * f;
      path
        ..moveTo(x(topX), y(_rimY))
        ..lineTo(x(bottomX), y(_baseY));
    }

    // Two rails across.
    for (final t in const [0.42, 0.78]) {
      final half = _halfWidthAt(t);
      final at = _rimY + (_baseY - _rimY) * t;
      path
        ..moveTo(x(-half), y(at))
        ..lineTo(x(half), y(at));
    }

    // The handle, arching over the rim.
    path
      ..moveTo(x(-0.17), y(_rimY))
      ..cubicTo(
        x(-0.17),
        y(_rimY - 0.26),
        x(0.17),
        y(_rimY - 0.26),
        x(0.17),
        y(_rimY),
      );

    return path;
  }

  /// The basket's inside, used to clip the shopping so a jar never hangs over the wire.
  static Path interior(double side) => Path()
    ..moveTo(-_rimHalf * side, _rimY * side)
    ..lineTo(-_baseHalf * side, _baseY * side)
    ..lineTo(_baseHalf * side, _baseY * side)
    ..lineTo(_rimHalf * side, _rimY * side)
    ..close();

  /// Draws the basket, sketched to [progress] (0 nothing, 1 the whole thing).
  static void paintBasket(
    Canvas canvas,
    double side,
    double progress,
    double opacity,
  ) {
    if (progress <= 0 || opacity <= 0.01) return;

    final full = outline(side);
    final drawn = Path();
    for (final metric in full.computeMetrics()) {
      drawn.addPath(
        metric.extractPath(0, metric.length * progress.clamp(0.0, 1.0)),
        Offset.zero,
      );
    }

    // A wider, fainter stroke under the wire reads as the light around it. Deliberately not
    // a MaskFilter: a blurred path is re-blurred on every frame, and the launch animation
    // cannot afford a single one of those, let alone one per element.
    final glow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = side * 0.030
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = Colors.white.withValues(alpha: 0.12 * opacity);
    final wire = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = side * 0.011
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = Colors.white.withValues(alpha: 0.92 * opacity);

    canvas
      ..drawPath(drawn, glow)
      ..drawPath(drawn, wire);
  }
}

/// One thing bought: a bottle, a box, a tin, a sack. Four shapes is enough - a basket reads as
/// full from the colours and the overlap, not from anyone identifying the groceries.
enum Goods { bottle, box, tin, sack }

class FallingItem {
  const FallingItem({
    required this.goods,
    required this.restX,
    required this.restY,
    required this.width,
    required this.height,
    required this.colour,
    required this.delay,
    required this.spin,
    required this.tilt,
  });

  /// The shopping, in the order it lands. Positions are in units of the scene's side, with
  /// the basket's rim at -0.40 and its base at 0.34; they are packed so later arrivals sit in
  /// front of and above earlier ones, which is what makes a heap read as a heap.
  static const all = <FallingItem>[
    FallingItem(
      goods: Goods.sack,
      restX: -0.17,
      restY: 0.16,
      width: 0.21,
      height: 0.26,
      colour: AppTheme.brass,
      delay: 0.00,
      spin: -0.5,
      tilt: -0.08,
    ),
    FallingItem(
      goods: Goods.box,
      restX: 0.10,
      restY: 0.18,
      width: 0.20,
      height: 0.20,
      colour: AppTheme.brassLight,
      delay: 0.08,
      spin: 0.6,
      tilt: 0.06,
    ),
    FallingItem(
      goods: Goods.bottle,
      restX: -0.04,
      restY: 0.02,
      width: 0.11,
      height: 0.34,
      colour: AppTheme.forest100,
      delay: 0.17,
      spin: -0.4,
      tilt: -0.05,
    ),
    FallingItem(
      goods: Goods.tin,
      restX: 0.19,
      restY: 0.04,
      width: 0.14,
      height: 0.17,
      colour: Colors.white,
      delay: 0.26,
      spin: 0.7,
      tilt: 0.1,
    ),
    FallingItem(
      goods: Goods.box,
      restX: -0.21,
      restY: -0.02,
      width: 0.17,
      height: 0.17,
      colour: Colors.white,
      delay: 0.34,
      spin: -0.7,
      tilt: -0.12,
    ),
    FallingItem(
      goods: Goods.bottle,
      restX: 0.07,
      restY: -0.08,
      width: 0.10,
      height: 0.30,
      colour: AppTheme.brassLight,
      delay: 0.43,
      spin: 0.5,
      tilt: 0.09,
    ),
    FallingItem(
      goods: Goods.tin,
      restX: -0.09,
      restY: -0.10,
      width: 0.13,
      height: 0.15,
      colour: AppTheme.brass,
      delay: 0.52,
      spin: -0.6,
      tilt: -0.07,
    ),
  ];

  final Goods goods;
  final double restX;
  final double restY;
  final double width;
  final double height;
  final Color colour;

  /// When it is dropped, as a fraction of the fall beat.
  final double delay;

  /// Turns while falling, signed, and the angle it comes to rest at.
  final double spin;
  final double tilt;
}

/// Paints the shopping falling into the basket.
///
/// [progress] runs 0 to 1 across the whole fall. Each item is dropped at its own delay, falls
/// from above the screen, and settles with a short bounce - things land, they do not glide.
void paintGoods(Canvas canvas, double side, double progress, double opacity) {
  if (progress <= 0 || opacity <= 0.01) return;

  canvas.save();
  canvas.clipPath(BasketScene.interior(side));

  for (final item in FallingItem.all) {
    final span = 1 - item.delay;
    final t = span <= 0
        ? 1.0
        : ((progress - item.delay) / span).clamp(0.0, 1.0);
    if (t <= 0) continue;

    // Fall, then a small settle. The bounce is what sells the weight.
    final fallen = t < 0.82
        ? Curves.easeIn.transform(t / 0.82)
        : 1 + 0.06 * math.sin((t - 0.82) / 0.18 * math.pi) * (1 - t);
    final from = -0.95; // above the rim, off the top of the scene
    final y = from + (item.restY - from) * fallen;
    final angle = item.spin * (1 - fallen) * 2.4 + item.tilt * fallen;

    canvas.save();
    canvas.translate(item.restX * side, y * side);
    canvas.rotate(angle);
    _paintOne(canvas, item, side, opacity);
    canvas.restore();
  }
  canvas.restore();
}

void _paintOne(Canvas canvas, FallingItem item, double side, double opacity) {
  final w = item.width * side;
  final h = item.height * side;
  final body = Paint()..color = item.colour.withValues(alpha: opacity);
  final shade = Paint()..color = Colors.black.withValues(alpha: 0.14 * opacity);
  final label = Paint()..color = Colors.white.withValues(alpha: 0.5 * opacity);

  switch (item.goods) {
    case Goods.bottle:
      // A neck, a shoulder, a body - the silhouette does the work.
      final neck = RRect.fromLTRBR(
        -w * 0.17,
        -h / 2,
        w * 0.17,
        -h * 0.26,
        Radius.circular(w * 0.1),
      );
      final trunk = RRect.fromLTRBR(
        -w / 2,
        -h * 0.3,
        w / 2,
        h / 2,
        Radius.circular(w * 0.22),
      );
      canvas
        ..drawRRect(neck, body)
        ..drawRRect(trunk, body)
        ..drawRect(Rect.fromLTRB(-w / 2, -h * 0.04, w / 2, h * 0.12), label);
    case Goods.box:
      final r = RRect.fromLTRBR(
        -w / 2,
        -h / 2,
        w / 2,
        h / 2,
        Radius.circular(w * 0.08),
      );
      canvas
        ..drawRRect(r, body)
        // A flap, so a square reads as a carton.
        ..drawRect(Rect.fromLTRB(-w / 2, -h / 2, w / 2, -h * 0.26), shade);
    case Goods.tin:
      final r = RRect.fromLTRBR(
        -w / 2,
        -h / 2,
        w / 2,
        h / 2,
        Radius.circular(w * 0.18),
      );
      canvas
        ..drawRRect(r, body)
        ..drawRect(Rect.fromLTRB(-w / 2, -h * 0.16, w / 2, h * 0.16), label);
    case Goods.sack:
      // A bag: narrower at the neck, gathered at the top.
      final path = Path()
        ..moveTo(-w * 0.34, -h / 2)
        ..lineTo(-w / 2, h / 2)
        ..lineTo(w / 2, h / 2)
        ..lineTo(w * 0.34, -h / 2)
        ..close();
      canvas
        ..drawPath(path, body)
        ..drawRect(
          Rect.fromLTRB(-w * 0.36, -h * 0.5, w * 0.36, -h * 0.34),
          shade,
        );
  }
}

/// A soft shadow under the basket, so the scene sits on something.
void paintFloor(Canvas canvas, double side, double opacity) {
  if (opacity <= 0.01) return;
  canvas.drawOval(
    Rect.fromCenter(
      center: Offset(0, side * 0.40),
      width: side * 0.78,
      height: side * 0.10,
    ),
    Paint()
      ..shader = ui.Gradient.radial(Offset(0, side * 0.40), side * 0.42, [
        Colors.black.withValues(alpha: 0.26 * opacity),
        const Color(0x00000000),
      ]),
  );
}
