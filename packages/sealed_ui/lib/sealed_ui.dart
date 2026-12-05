import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

/// Timings for local interaction feedback. Security transitions stay immediate.
abstract final class SealedMotion {
  static const pressIn = Duration(milliseconds: 85);
  static const release = Duration(milliseconds: 145);
  static const change = Duration(milliseconds: 170);
  static const settling = Curves.easeOutCubic;

  static Duration duration(BuildContext context, Duration normal) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : normal;

  static AnimationStyle overlay(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context)
      ? AnimationStyle.noAnimation
      : const AnimationStyle(
          duration: Duration(milliseconds: 220),
          reverseDuration: Duration(milliseconds: 165),
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );

  /// Keeps the native button's gestures, keyboard handling, and haptics.
  static Widget buttonContent(
    BuildContext context,
    Set<WidgetState> states,
    Widget? child,
  ) => _PressScale(
    pressed: states.contains(WidgetState.pressed),
    scale: 0.96,
    child: child ?? const SizedBox.shrink(),
  );
}

/// Adds press feedback to a control while leaving the child in charge of input.
class SealedPress extends StatefulWidget {
  const SealedPress({
    super.key,
    required this.child,
    this.enabled = true,
    this.scale = 0.96,
  });

  final Widget child;
  final bool enabled;
  final double scale;

  @override
  State<SealedPress> createState() => _SealedPressState();
}

class _SealedPressState extends State<SealedPress> {
  int? _pointer;
  Offset? _origin;

  @override
  void didUpdateWidget(SealedPress oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) {
      _pointer = null;
      _origin = null;
    }
  }

  void _down(PointerDownEvent event) {
    if (!widget.enabled ||
        _pointer != null ||
        event.buttons != kPrimaryButton) {
      return;
    }
    setState(() {
      _pointer = event.pointer;
      _origin = event.position;
    });
  }

  void _release(int pointer) {
    if (pointer != _pointer) return;
    setState(() {
      _pointer = null;
      _origin = null;
    });
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: _down,
    onPointerUp: (event) => _release(event.pointer),
    onPointerCancel: (event) => _release(event.pointer),
    onPointerMove: (event) {
      final origin = _origin;
      if (event.pointer == _pointer &&
          origin != null &&
          (event.position - origin).distanceSquared > kTouchSlop * kTouchSlop) {
        _release(event.pointer);
      }
    },
    child: _PressScale(
      pressed: widget.enabled && _pointer != null,
      scale: widget.scale,
      child: widget.child,
    ),
  );
}

class _PressScale extends StatelessWidget {
  const _PressScale({
    required this.pressed,
    required this.scale,
    required this.child,
  });

  final bool pressed;
  final double scale;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: pressed ? scale : 1),
      duration: pressed ? SealedMotion.pressIn : SealedMotion.release,
      curve: SealedMotion.settling,
      child: child,
      builder: (_, amount, content) => Transform.scale(
        scale: amount,
        transformHitTests: false,
        child: content,
      ),
    );
  }
}

/// A keyed entrance for local content changes, without retaining old content.
class SealedReveal extends StatelessWidget {
  const SealedReveal({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: SealedMotion.change,
      curve: SealedMotion.settling,
      child: child,
      builder: (_, progress, content) => Opacity(
        opacity: progress,
        child: Transform.translate(
          offset: Offset(0, 6 * (1 - progress)),
          transformHitTests: false,
          child: content,
        ),
      ),
    );
  }
}
