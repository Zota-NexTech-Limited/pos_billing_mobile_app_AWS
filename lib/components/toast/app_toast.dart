import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';

enum ToastType { success, error, warning, info }

/// Top toast used across the app (replaces SnackBar).
///
///   AppToast.success(context, 'Party created');
///   AppToast.error(context, 'Please fix the highlighted fields', title: 'Check details');
///
/// • Slides down from the top with a fade
/// • Coloured border + coloured glow shadow per type (red for error …)
/// • Auto hides after [duration]; tap ✕ or swipe up to close
/// • Only one toast on screen – a new one replaces the old one
class AppToast {
  static OverlayEntry? _current;
  static GlobalKey<_ToastViewState>? _currentKey;

  static void success(BuildContext context, String message, {String? title}) =>
      show(
        context,
        message: message,
        title: title ?? 'Success',
        type: ToastType.success,
      );

  static void error(BuildContext context, String message, {String? title}) =>
      show(
        context,
        message: message,
        title: title ?? 'Something went wrong',
        type: ToastType.error,
      );

  static void warning(BuildContext context, String message, {String? title}) =>
      show(
        context,
        message: message,
        title: title ?? 'Warning',
        type: ToastType.warning,
      );

  static void info(BuildContext context, String message, {String? title}) =>
      show(
        context,
        message: message,
        title: title ?? 'Info',
        type: ToastType.info,
      );

  static void show(
    BuildContext context, {
    required String message,
    String? title,
    ToastType type = ToastType.info,
    Duration duration = const Duration(seconds: 3),
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    _removeCurrent();

    final key = GlobalKey<_ToastViewState>();
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _ToastView(
        key: key,
        title: title,
        message: message,
        type: type,
        duration: duration,
        onDismissed: () {
          if (_current == entry) {
            _current = null;
            _currentKey = null;
          }
          if (entry.mounted) entry.remove();
        },
      ),
    );
    _current = entry;
    _currentKey = key;
    overlay.insert(entry);
  }

  /// Close the visible toast (with animation).
  static void hide() => _currentKey?.currentState?.dismiss();

  static void _removeCurrent() {
    if (_current?.mounted ?? false) _current!.remove();
    _current = null;
    _currentKey = null;
  }
}

///****************************************************
/// Look per type

class _ToastStyle {
  final Color color;
  final Color tint;
  final IconData icon;
  const _ToastStyle(this.color, this.tint, this.icon);

  static _ToastStyle of(ToastType type) => switch (type) {
    ToastType.success => const _ToastStyle(
      AppColors.success,
      Color(0xFFE8F6EF),
      Icons.check_circle_rounded,
    ),
    ToastType.error => const _ToastStyle(
      AppColors.error,
      Color(0xFFFDECEC),
      Icons.error_rounded,
    ),
    ToastType.warning => const _ToastStyle(
      AppColors.warning,
      AppColors.goldLight,
      Icons.warning_amber_rounded,
    ),
    ToastType.info => const _ToastStyle(
      AppColors.primary,
      AppColors.accentLight,
      Icons.info_rounded,
    ),
  };
}

///****************************************************
/// Animated toast card

class _ToastView extends StatefulWidget {
  final String? title;
  final String message;
  final ToastType type;
  final Duration duration;
  final VoidCallback onDismissed;

  const _ToastView({
    super.key,
    required this.title,
    required this.message,
    required this.type,
    required this.duration,
    required this.onDismissed,
  });

  @override
  State<_ToastView> createState() => _ToastViewState();
}

class _ToastViewState extends State<_ToastView> with TickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    reverseDuration: const Duration(milliseconds: 260),
  );
  late final AnimationController _timerBar = AnimationController(
    vsync: this,
    duration: widget.duration,
  );

  late final Animation<Offset> _slide =
      Tween(begin: const Offset(0, -1.2), end: Offset.zero).animate(
        CurvedAnimation(
          parent: _controller,
          curve: Curves.easeOutBack,
          reverseCurve: Curves.easeIn,
        ),
      );
  late final Animation<double> _fade = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOut,
  );

  Timer? _timer;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _controller.forward();
    _timerBar.forward();
    _timer = Timer(widget.duration, dismiss);
  }

  Future<void> dismiss() async {
    if (_closing || !mounted) return;
    _closing = true;
    _timer?.cancel();
    await _controller.reverse();
    widget.onDismissed();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    _timerBar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = _ToastStyle.of(widget.type);
    final topPadding = MediaQuery.of(context).padding.top;

    return Positioned(
      top: topPadding + AppSpacing.sm,
      left: AppSpacing.md,
      right: AppSpacing.md,
      child: SlideTransition(
        position: _slide,
        child: FadeTransition(
          opacity: _fade,
          child: GestureDetector(
            // swipe up to close
            onVerticalDragEnd: (d) {
              if ((d.primaryVelocity ?? 0) < -100) dismiss();
            },
            child: Material(
              color: Colors.transparent,
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                  border: Border.all(color: style.color, width: 1.4),
                  boxShadow: [
                    BoxShadow(
                      color: style.color.withValues(alpha: 0.28),
                      blurRadius: 24,
                      spreadRadius: 1,
                      offset: const Offset(0, 8),
                    ),
                    BoxShadow(
                      color: AppColors.shadow.withValues(alpha: 0.18),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.sm,
                          AppSpacing.sm,
                          AppSpacing.xxs,
                          AppSpacing.sm,
                        ),
                        child: Row(
                          children: [
                            // icon in tinted circle with soft ring
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: style.tint,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: style.color.withValues(alpha: 0.25),
                                  width: 3,
                                ),
                              ),
                              child: Icon(
                                style.icon,
                                color: style.color,
                                size: 22,
                              ),
                            ),
                            AppSpacing.gapSm,
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (widget.title != null)
                                    Text(
                                      widget.title!,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: style.color,
                                      ),
                                    ),
                                  if (widget.title != null)
                                    const SizedBox(height: 2),
                                  Text(
                                    widget.message,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: AppColors.textPrimary,
                                      height: 1.35,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: dismiss,
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: AppColors.iconDefault,
                              ),
                            ),
                          ],
                        ),
                      ),
                      // time-left bar
                      AnimatedBuilder(
                        animation: _timerBar,
                        builder: (_, _) => LinearProgressIndicator(
                          value: 1 - _timerBar.value,
                          minHeight: 3,
                          backgroundColor: style.tint,
                          valueColor: AlwaysStoppedAnimation(style.color),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
