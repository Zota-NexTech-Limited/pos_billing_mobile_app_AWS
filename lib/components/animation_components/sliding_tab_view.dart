import 'package:flutter/material.dart';

/// Keeps every tab alive and slides between them:
///  • going to a tab on the RIGHT → new screen comes in from the right, old leaves to the left
///  • going to a tab on the LEFT  → new screen comes in from the left,  old leaves to the right
/// Tabs not involved in the change jump silently (no screen flashing across when skipping a tab).
class SlidingTabView extends StatelessWidget {
  final List<Widget> children;
  final int currentIndex;
  final int previousIndex;
  final Duration duration;
  final Curve curve;

  const SlidingTabView({
    super.key,
    required this.children,
    required this.currentIndex,
    required this.previousIndex,
    this.duration = const Duration(milliseconds: 380),
    this.curve = Curves.easeOutCubic,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: List.generate(children.length, (i) {
          final isCurrent = i == currentIndex;
          final isMoving = isCurrent || i == previousIndex;
          final offset = isCurrent
              ? Offset.zero
              : Offset(i < currentIndex ? -1 : 1, 0);

          return IgnorePointer(
            ignoring: !isCurrent,
            child: AnimatedSlide(
              offset: offset,
              duration: isMoving ? duration : Duration.zero,
              curve: curve,
              child: TickerMode(enabled: isCurrent, child: children[i]),
            ),
          );
        }),
      ),
    );
  }
}
