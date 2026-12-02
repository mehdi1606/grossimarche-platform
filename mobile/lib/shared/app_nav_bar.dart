import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';

/// One tab in [AppNavBar].
class NavItem {
  const NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    this.badge = 0,
  });

  /// Drawn when the tab is not the one showing.
  final IconData icon;

  /// Drawn when it is. Usually the filled twin of [icon].
  final IconData activeIcon;

  final String label;

  /// How many things are waiting behind this tab. 0 draws nothing.
  final int badge;
}

/// The tabs at the foot of the shop.
///
/// This is Material's own NavigationBar rebuilt, because the stock one cannot hold five
/// words. Its label is a plain `Text` with no line limit, laid out in a slot one fifth of
/// the screen wide: "Commandes" on a narrow phone - or any of them on a phone whose owner
/// has turned the system font up - wraps onto a second line the bar has no room for, and
/// the word comes out cut through the middle. Its selected pill is a hard-coded 64 wide,
/// which on a 360dp screen is nine tenths of the slot; that is what makes the bar look
/// crammed even when the words happen to fit.
///
/// Here nothing can wrap and nothing can be clipped. Before the row is laid out, all five
/// labels are measured in their widest form - bold, at the reader's own font size - and if
/// the longest one would not clear its gutter, every label steps down by the same fraction.
/// The same size for all five, whichever tab is open, on any screen and in any language.
class AppNavBar extends StatelessWidget {
  const AppNavBar({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelect,
  }) : assert(items.length > 0);

  final List<NavItem> items;

  /// Index into [items]. Out of range simply means no tab is marked.
  final int selected;

  final ValueChanged<int> onSelect;

  /// Clear space either side of a label, so two tabs never read as one phrase.
  static const double _gutter = 7;

  /// Past this the labels stop growing with the system font, as Material's bar also does:
  /// a bar that keeps growing eats the screen the shop is on.
  static const double _maxTextScale = 1.2;

  @override
  Widget build(BuildContext context) {
    final nav = Theme.of(context).navigationBarTheme;
    final selectedStyle =
        nav.labelTextStyle?.resolve(const {WidgetState.selected}) ??
        const TextStyle(fontSize: 12, fontWeight: FontWeight.w700);

    return Material(
      color: nav.backgroundColor ?? Colors.white,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppTheme.line)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: nav.height ?? 68,
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: _maxTextScale,
              // Inside the clamp, so the measuring below reads the same scale the labels
              // will actually be drawn at.
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final slot = constraints.maxWidth / items.length;
                  final scale = _scaleThatFits(
                    context,
                    style: selectedStyle,
                    available: math.max(slot - _gutter * 2, 1),
                  );
                  return Row(
                    children: [
                      for (final (index, item) in items.indexed)
                        Expanded(
                          child: _Slot(
                            item: item,
                            index: index,
                            count: items.length,
                            selected: index == selected,
                            // Narrower than the slot by a clear margin, so the pills read as
                            // five separate places rather than one striped band.
                            pillWidth: (slot - 20).clamp(38.0, 54.0),
                            labelScale: scale,
                            onTap: () {
                              if (index != selected) {
                                HapticFeedback.selectionClick();
                              }
                              onSelect(index);
                            },
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The largest fraction of the theme's label size at which every one of the labels still
  /// fits its slot. 1 whenever they all already do, which is the normal case.
  double _scaleThatFits(
    BuildContext context, {
    required TextStyle style,
    required double available,
  }) {
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    var scale = 1.0;
    for (final item in items) {
      final painter = TextPainter(
        text: TextSpan(text: item.label, style: style),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      if (width > available) scale = math.min(scale, available / width);
    }
    return scale;
  }
}

class _Slot extends StatefulWidget {
  const _Slot({
    required this.item,
    required this.index,
    required this.count,
    required this.selected,
    required this.pillWidth,
    required this.labelScale,
    required this.onTap,
  });

  final NavItem item;
  final int index;
  final int count;
  final bool selected;
  final double pillWidth;
  final double labelScale;
  final VoidCallback onTap;

  @override
  State<_Slot> createState() => _SlotState();
}

class _SlotState extends State<_Slot> {
  /// Where the ripple goes. The whole slot takes the tap - a thumb should not have to aim -
  /// but the ink belongs on the pill, where the eye already is.
  final GlobalKey _pillKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final nav = Theme.of(context).navigationBarTheme;
    final states = <WidgetState>{if (widget.selected) WidgetState.selected};
    final icons = nav.iconTheme?.resolve(states);
    final style = nav.labelTextStyle?.resolve(states);
    final shape =
        nav.indicatorShape ??
        const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
        );

    return Semantics(
      container: true,
      button: true,
      selected: widget.selected,
      // "Onglet 4 sur 5" - without it a screen reader reads five loose words with no sense
      // of a row, which is how the stock bar would have announced them too.
      hint: MaterialLocalizations.of(context).tabLabel(
        tabIndex: widget.index + 1,
        tabCount: widget.count,
      ),
      child: _PillInk(
        pillKey: _pillKey,
        onTap: widget.onTap,
        customBorder: shape,
        splashColor: AppTheme.forest200.withValues(alpha: 0.45),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              // The count sits over the corner of the pill, outside its box. Without this it
              // would be cut off at the edge of the pill rather than drawn.
              clipBehavior: Clip.none,
              children: [
                AnimatedContainer(
                  key: _pillKey,
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  width: widget.pillWidth,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: ShapeDecoration(
                    color: widget.selected
                        ? (nav.indicatorColor ?? AppTheme.forest100)
                        : Colors.transparent,
                    shape: shape,
                  ),
                  child: Icon(
                    widget.selected ? widget.item.activeIcon : widget.item.icon,
                    size: icons?.size ?? 24,
                    color: icons?.color,
                  ),
                ),
                if (widget.item.badge > 0)
                  PositionedDirectional(
                    top: -4,
                    end: -2,
                    child: _Badge(count: widget.item.badge),
                  ),
              ],
            ),
            const SizedBox(height: 3),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppNavBar._gutter,
              ),
              child: SizedBox(
                width: double.infinity,
                // The measuring upstairs has already made the word fit; this is the guard
                // against the half pixel it may be out by, and it never has to act.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    widget.item.label,
                    maxLines: 1,
                    softWrap: false,
                    style: style?.copyWith(
                      fontSize: (style.fontSize ?? 12) * widget.labelScale,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// How many things are waiting behind a tab.
///
/// Red, because it is the one colour a shopkeeper already reads as "look here" - the same
/// one the app uses for a line short of stock. A ring of the bar's own white around it keeps
/// it legible where it overlaps the icon.
class _Badge extends StatelessWidget {
  const _Badge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    // Past nine the exact number stops being the point, and a three-digit bubble would be
    // wider than the pill it sits on.
    final text = count > 9 ? '9+' : '$count';
    return Container(
      constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppTheme.danger,
        shape: BoxShape.rectangle,
        borderRadius: const BorderRadius.all(Radius.circular(9)),
        border: Border.all(color: Colors.white, width: 1.5),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          height: 1.1,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// An ink response that splashes on the pill instead of over the whole slot.
class _PillInk extends InkResponse {
  const _PillInk({
    required this.pillKey,
    required super.onTap,
    required super.child,
    super.customBorder,
    super.splashColor,
  }) : super(containedInkWell: true, highlightColor: Colors.transparent);

  final GlobalKey pillKey;

  @override
  RectCallback? getRectCallback(RenderBox referenceBox) {
    return () {
      final pill = pillKey.currentContext?.findRenderObject();
      if (pill is! RenderBox || !pill.attached || !referenceBox.attached) {
        return Offset.zero & referenceBox.size;
      }
      return pill.localToGlobal(Offset.zero, ancestor: referenceBox) &
          pill.size;
    };
  }
}
