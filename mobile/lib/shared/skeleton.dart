import 'package:flutter/material.dart';

import '../core/theme.dart';

/// The shape of what is coming, while it is on its way.
///
/// A spinner on an empty screen says "something is happening somewhere"; grey cards in the
/// shape of the grid say "your products are loading, there will be about six of them". On the
/// 3G a Moroccan shopkeeper actually has, that difference is whether the app reads as slow or
/// as broken - and a wholesale catalogue is reloaded a dozen times a day.
///
/// One controller for the whole group, driving a [FadeTransition]: the grey boxes themselves
/// never rebuild, so the pulse costs a composited opacity rather than a tree walk per frame.
class ProductGridSkeleton extends StatefulWidget {
  const ProductGridSkeleton({
    super.key,
    this.rows = 3,
    this.columns = 2,
    this.aspectRatio = 0.62,
    this.padding = const EdgeInsets.fromLTRB(16, 4, 16, 0),
  });

  final int rows;
  final int columns;
  final double aspectRatio;
  final EdgeInsets padding;

  @override
  State<ProductGridSkeleton> createState() => _ProductGridSkeletonState();
}

class _ProductGridSkeletonState extends State<ProductGridSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Somebody who has asked their phone to stop animating things gets still grey boxes,
    // which say the same thing. Read here rather than in initState: asking MediaQuery for
    // anything before initState has returned is an error, and the setting can change under a
    // screen that is already on.
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse.stop();
      _pulse.value = 0; // the opacity tween starts at full
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final card = _SkeletonCard(aspectRatio: widget.aspectRatio);
    return FadeTransition(
      opacity: Tween(
        begin: 1.0,
        end: 0.45,
      ).animate(CurvedAnimation(parent: _pulse, curve: Curves.easeInOut)),
      child: Padding(
        padding: widget.padding,
        child: _clipped(
          Column(
            children: [
              for (var row = 0; row < widget.rows; row++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (
                        var column = 0;
                        column < widget.columns;
                        column++
                      ) ...[
                        if (column > 0) const SizedBox(width: 14),
                        Expanded(child: card),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Lets a column of placeholders be dropped into a space that may be shorter than they are.
///
/// Three rows of cards do not fit a half-screen pane, and a column that does not fit is a
/// striped overflow banner across the screen - which is what a customer would have seen for
/// the first frames of every aisle. Given a height, the rows are laid out freely and cut off
/// at the bottom like a real list; given none, they are left exactly as they are.
Widget _clipped(Widget child) => LayoutBuilder(
  builder: (context, constraints) => constraints.maxHeight.isFinite
      ? SingleChildScrollView(
          physics: const NeverScrollableScrollPhysics(),
          child: child,
        )
      : child,
);

class _SkeletonCard extends StatelessWidget {
  const _SkeletonCard({required this.aspectRatio});

  final double aspectRatio;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: aspectRatio,
    child: DecoratedBox(
      decoration: AppTheme.card(),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Expanded(child: SkeletonBox(radius: 14)),
            const SizedBox(height: 10),
            const SkeletonBox(height: 11, widthFactor: 0.85),
            const SizedBox(height: 6),
            const SkeletonBox(height: 11, widthFactor: 0.5),
            const SizedBox(height: 10),
            Row(
              children: const [
                SkeletonBox(height: 14, width: 62),
                Spacer(),
                SkeletonBox(height: 30, width: 30, radius: 15),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// One grey placeholder. Sand rather than grey: the page is cream, and a neutral grey on cream
/// reads as a rendering fault.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.height,
    this.width,
    this.widthFactor,
    this.radius = 6,
  });

  final double? height;
  final double? width;

  /// A share of the space available, for a line of text whose length is not known.
  final double? widthFactor;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      height: height,
      width: width,
      decoration: BoxDecoration(
        color: AppTheme.sand,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
    if (widthFactor == null) return box;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: FractionallySizedBox(widthFactor: widthFactor, child: box),
    );
  }
}

/// The rail of aisles, while the categories are loading.
class AisleRailSkeleton extends StatelessWidget {
  const AisleRailSkeleton({super.key, this.count = 8});

  final int count;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: _clipped(
      Column(
        children: [
          for (var i = 0; i < count; i++)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              child: Column(
                children: [
                  SkeletonBox(height: 38, width: 38, radius: 12),
                  SizedBox(height: 7),
                  SkeletonBox(height: 8, widthFactor: 0.9),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}
