// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math';

import 'package:fluffychat/widgets/spatial/spatial_motion.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

class SwipeToReply extends StatefulWidget {
  final Widget child;
  final void Function() onReply;
  final bool rightToLeft;

  static const double threshold = 64;

  const SwipeToReply({
    required this.child,
    required this.onReply,
    this.rightToLeft = false,
    super.key,
  });

  @override
  State<SwipeToReply> createState() => _SwipeToReplyState();
}

class _SwipeToReplyState extends State<SwipeToReply>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
    upperBound: SwipeToReply.threshold * 1.5,
  );

  bool _thresholdReached = false;
  bool _notified = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double get _direction {
    final ltr = Directionality.of(context) == TextDirection.ltr;
    return ltr != widget.rightToLeft ? 1 : -1;
  }

  void _onDragUpdate(DragUpdateDetails details) {
    _controller.value += details.primaryDelta! * _direction;
    final reached = _controller.value >= SwipeToReply.threshold;
    if (reached && !_notified) {
      SpatialMotion.feedback(context);
      _notified = true;
    }
    _thresholdReached = reached;
  }

  void _onDragEnd([DragEndDetails? details]) {
    final reply = details != null && _thresholdReached;
    _notified = false;
    _thresholdReached = false;
    if (SpatialMotion.reduced(context)) {
      _controller.value = 0;
    } else {
      _controller.animateWith(
        ScrollSpringSimulation(
          SpringDescription.withDampingRatio(mass: 1, stiffness: 900),
          _controller.value,
          0,
          0,
          tolerance: const Tolerance(distance: .1, velocity: 2),
        ),
      );
    }
    if (reply) widget.onReply();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Once a drag wins the arena, Flutter may report a pointer cancel as
    // DragEnd. Clear the action before the recognizer finishes that drag.
    return Listener(
      onPointerCancel: (_) => _thresholdReached = false,
      child: GestureDetector(
        // Mouse drags are left to text selection.
        supportedDevices: const {PointerDeviceKind.touch},
        onHorizontalDragUpdate: _onDragUpdate,
        onHorizontalDragEnd: _onDragEnd,
        onHorizontalDragCancel: _onDragEnd,
        child: AnimatedBuilder(
          animation: _controller,
          child: widget.child,
          builder: (context, child) {
            final progress = min(
              1.0,
              _controller.value / SwipeToReply.threshold,
            );
            return Stack(
              alignment: _direction > 0 ? .centerLeft : .centerRight,
              children: [
                if (progress > 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    child: Opacity(
                      opacity: progress,
                      child: Transform.scale(
                        scale: 0.5 + progress / 2,
                        child: Material(
                          color: theme.colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(64),
                          child: Padding(
                            padding: const EdgeInsets.all(8.0),
                            child: Icon(
                              Icons.reply_outlined,
                              color: theme.colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                Transform.translate(
                  offset: Offset(_controller.value * _direction, 0),
                  child: child,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
