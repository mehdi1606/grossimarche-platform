import 'package:flutter/material.dart';

import '../core/i18n/language.dart';
import '../core/theme.dart';

/// A way back up, once there is a way back up to want.
///
/// A category with two hundred references is a long way down, and the only route home today is
/// the same flick repeated thirty times. It appears after about two screens of scrolling and
/// hides itself again at the top, so it is never in the way of a short list.
class ScrollToTop extends StatefulWidget {
  const ScrollToTop({
    super.key,
    required this.controller,
    required this.child,
    this.after = 1200,
    this.inset = const EdgeInsetsDirectional.only(bottom: 18, end: 16),
  });

  final ScrollController controller;
  final Widget child;

  /// How far down the button is worth offering, in pixels.
  final double after;

  final EdgeInsetsDirectional inset;

  @override
  State<ScrollToTop> createState() => _ScrollToTopState();
}

class _ScrollToTopState extends State<ScrollToTop> {
  bool _show = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(ScrollToTop old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_onScroll);
      widget.controller.addListener(_onScroll);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onScroll);
    super.dispose();
  }

  void _onScroll() {
    if (!widget.controller.hasClients) return;
    final show = widget.controller.offset > widget.after;
    // Only when the answer changes: a scroll fires this on every frame, and setState on each
    // one would rebuild the whole list while it is moving.
    if (show != _show && mounted) setState(() => _show = show);
  }

  Future<void> _up() => widget.controller.animateTo(
    0,
    duration: const Duration(milliseconds: 420),
    curve: Curves.easeOutCubic,
  );

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      widget.child,
      PositionedDirectional(
        bottom: widget.inset.bottom,
        end: widget.inset.end,
        child: AnimatedSlide(
          offset: _show ? Offset.zero : const Offset(0, 1.4),
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          child: AnimatedOpacity(
            opacity: _show ? 1 : 0,
            duration: const Duration(milliseconds: 180),
            // Not just invisible: an unseen button must not swallow a tap meant for the card
            // underneath it.
            child: IgnorePointer(
              ignoring: !_show,
              child: Material(
                color: Colors.white,
                shape: const CircleBorder(
                  side: BorderSide(color: AppTheme.line),
                ),
                elevation: 0,
                child: IconButton(
                  tooltip: context.l10n.backToTop,
                  icon: const Icon(
                    Icons.keyboard_arrow_up,
                    color: AppTheme.emeraldDark,
                  ),
                  onPressed: _up,
                ),
              ),
            ),
          ),
        ),
      ),
    ],
  );
}
