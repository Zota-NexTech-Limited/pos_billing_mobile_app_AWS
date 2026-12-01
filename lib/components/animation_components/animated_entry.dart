import 'package:flutter/material.dart';

enum AnimationDirection {
  left,
  right,
  top,
  bottom,
}

class AnimatedEntry extends StatefulWidget {
  final Widget child;
  final AnimationDirection direction;
  final Duration duration;
  final Duration delay;
  final double offset;
  final Curve curve;

  const AnimatedEntry({
    super.key,
    required this.child,
    this.direction = AnimationDirection.bottom,
    this.duration = const Duration(milliseconds: 600),
    this.delay = Duration.zero,
    this.offset = 0.3,
    this.curve = Curves.easeOutCubic,
  });

  @override
  State<AnimatedEntry> createState() => _AnimatedEntryState();
}

class _AnimatedEntryState extends State<AnimatedEntry>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _fadeAnimation;

  Offset get _beginOffset {
    switch (widget.direction) {
      case AnimationDirection.left:
        return Offset(-widget.offset, 0);
      case AnimationDirection.right:
        return Offset(widget.offset, 0);
      case AnimationDirection.top:
        return Offset(0, -widget.offset);
      case AnimationDirection.bottom:
        return Offset(0, widget.offset);
    }
  }

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );

    _slideAnimation = Tween<Offset>(
      begin: _beginOffset,
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: widget.curve,
      ),
    );

    _fadeAnimation = Tween<double>(
      begin: 0,
      end: 1,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: widget.curve,
      ),
    );

    _startAnimation();
  }

  Future<void> _startAnimation() async {
    if (widget.delay > Duration.zero) {
      await Future.delayed(widget.delay);
    }

    if (mounted) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideAnimation,
        child: widget.child,
      ),
    );
  }
}