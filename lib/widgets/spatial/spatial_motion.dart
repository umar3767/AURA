// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

abstract final class SpatialMotion {
  static const down = Duration(milliseconds: 85);
  static const release = Duration(milliseconds: 180);
  static const micro = Duration(milliseconds: 140);
  static const selection = Duration(milliseconds: 210);
  static const content = Duration(milliseconds: 210);
  static const push = Duration(milliseconds: 320);
  static const pop = Duration(milliseconds: 270);
  static const message = Duration(milliseconds: 190);
  static const dismiss = Duration(milliseconds: 180);
  static const arrive = Cubic(.2, .8, .2, 1);
  static const change = Cubic(.4, 0, .2, 1);

  static bool reduced(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context) ||
      MediaQuery.accessibleNavigationOf(context);

  static Duration time(BuildContext context, Duration duration) =>
      reduced(context) ? Duration.zero : duration;

  static void feedback(BuildContext context) {
    if (reduced(context)) return;
    final platform = Theme.of(context).platform;
    if (platform == TargetPlatform.android || platform == TargetPlatform.iOS) {
      HapticFeedback.selectionClick();
    }
  }

  static AnimationStyle menu(BuildContext context) => reduced(context)
      ? AnimationStyle.noAnimation
      : const AnimationStyle(
          duration: content,
          reverseDuration: dismiss,
          curve: arrive,
        );
}

/// RenderAnimatedSize cannot safely finish a zero-duration transition
/// during layout. Skip the render object entirely for reduced motion.
class SpatialResize extends StatelessWidget {
  const SpatialResize({
    required this.child,
    this.alignment = Alignment.center,
    this.duration = SpatialMotion.content,
    this.curve = SpatialMotion.arrive,
    super.key,
  });

  final Widget child;
  final AlignmentGeometry alignment;
  final Duration duration;
  final Curve curve;

  @override
  Widget build(BuildContext context) => SpatialMotion.reduced(context)
      ? child
      : AnimatedSize(
          duration: duration,
          curve: curve,
          alignment: alignment,
          child: child,
        );
}

/// Observe touch without competing with tap, long press, scroll or semantics.
class SpatialPress extends StatefulWidget {
  const SpatialPress({required this.child, super.key});
  final Widget child;

  @override
  State<SpatialPress> createState() => _SpatialPressState();
}

class _SpatialPressState extends State<SpatialPress> {
  int? _pointer;
  Offset? _origin;

  void _release(PointerEvent event) {
    if (event.pointer == _pointer) setState(() => _pointer = null);
  }

  @override
  Widget build(BuildContext context) {
    final reduced = SpatialMotion.reduced(context);
    final pressed = _pointer != null && !reduced;
    return Listener(
      onPointerDown: (event) {
        if (reduced || _pointer != null) return;
        _origin = event.position;
        setState(() => _pointer = event.pointer);
      },
      onPointerMove: (event) {
        if (event.pointer == _pointer &&
            (event.position - _origin!).distanceSquared > 100) {
          _release(event);
        }
      },
      onPointerUp: _release,
      onPointerCancel: _release,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: pressed ? .965 : 1),
        duration: SpatialMotion.time(
          context,
          pressed ? SpatialMotion.down : SpatialMotion.release,
        ),
        curve: SpatialMotion.arrive,
        builder: (_, scale, child) => Transform.scale(
          scale: scale,
          transformHitTests: false,
          child: child,
        ),
        child: widget.child,
      ),
    );
  }
}

/// One subtree, one hit target. A changed identity can restart the motion
/// without replacing the child's state (focus, scroll controller or draft).
class SpatialArrival extends StatefulWidget {
  const SpatialArrival({
    required this.child,
    this.identity,
    this.enter = true,
    this.distance = 6,
    this.fadeFrom = 1,
    this.duration = SpatialMotion.content,
    super.key,
  });
  final Widget child;
  final Object? identity;
  final bool enter;
  final double distance;
  final double fadeFrom;
  final Duration duration;

  @override
  State<SpatialArrival> createState() => _SpatialArrivalState();
}

class _SpatialArrivalState extends State<SpatialArrival>
    with SingleTickerProviderStateMixin {
  AnimationController? _progress;
  bool _initial = true;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (SpatialMotion.reduced(context)) {
      _progress?.value = 1;
    } else if (_initial && widget.enter) {
      _start();
    }
    _initial = false;
  }

  @override
  void didUpdateWidget(SpatialArrival oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.identity != oldWidget.identity &&
        !SpatialMotion.reduced(context)) {
      _start();
    }
  }

  void _start() {
    final animation = _progress ??= AnimationController(vsync: this);
    animation.duration = widget.duration;
    animation.forward(from: animation.isAnimating ? animation.value : 0);
  }

  @override
  void dispose() {
    _progress?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_progress == null && widget.identity == null) return widget.child;
    final progress = _progress ?? kAlwaysCompleteAnimation;
    return AnimatedBuilder(
      animation: progress,
      child: widget.child,
      builder: (context, child) {
        final remaining = 1 - SpatialMotion.arrive.transform(progress.value);
        return Transform.translate(
          offset: Offset(0, remaining * widget.distance),
          child: widget.fadeFrom == 1
              ? child
              : Opacity(
                  opacity: 1 - (1 - widget.fadeFrom) * remaining,
                  child: child,
                ),
        );
      },
    );
  }
}

/// Keep platform transitions (including Android predictive back) on
/// hierarchical pages. No second animation on top of a Navigator transition.
class SpatialPage extends MaterialPage<dynamic> {
  const SpatialPage({
    required super.child,
    required this.reducedMotion,
    super.key,
    super.restorationId,
  });
  final bool reducedMotion;
  @override
  Route<dynamic> createRoute(BuildContext context) =>
      _SpatialRoute(settings: this);
}

class _SpatialRoute extends PageRoute<dynamic>
    with MaterialRouteTransitionMixin<dynamic> {
  _SpatialRoute({required super.settings});
  @override
  Widget buildContent(BuildContext context) => (settings as SpatialPage).child;
  @override
  bool get maintainState => true;
  @override
  Duration get transitionDuration => (settings as SpatialPage).reducedMotion
      ? Duration.zero
      : SpatialMotion.push;
  @override
  Duration get reverseTransitionDuration =>
      (settings as SpatialPage).reducedMotion
      ? Duration.zero
      : SpatialMotion.pop;
}
