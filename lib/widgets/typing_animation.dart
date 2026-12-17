// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:fluffychat/widgets/spatial/spatial_motion.dart';
import 'package:material_ui/material_ui.dart';

class TypingAnimation extends StatefulWidget {
  final double size;
  final bool animate;
  const TypingAnimation({this.size = 8, this.animate = true, super.key});
  @override
  State<TypingAnimation> createState() => _TypingAnimationState();
}

class _TypingAnimationState extends State<TypingAnimation>
    with SingleTickerProviderStateMixin {
  AnimationController? _phase;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(TypingAnimation oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (!widget.animate ||
        SpatialMotion.reduced(context) ||
        !TickerMode.valuesOf(context).enabled) {
      _phase?.stop();
      return;
    }
    final phase = _phase ??= AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    if (!phase.isAnimating) phase.repeat();
  }

  @override
  void dispose() {
    _phase?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(widget.size * 4.5, widget.size * 2),
    painter: _Dots(
      Theme.of(context).colorScheme.primary,
      _phase?.isAnimating == true ? _phase : null,
    ),
  );
}

class _Dots extends CustomPainter {
  _Dots(this.color, this.phase) : super(repaint: phase);
  final Color color;
  final Animation<double>? phase;
  @override
  void paint(Canvas canvas, Size size) {
    final step = size.width / 3;
    final paint = Paint();
    for (var i = 0; i < 3; i++) {
      final opacity = phase == null
          ? 1.0
          : .7 + .3 * math.cos(2 * math.pi * (phase!.value - i / 3));
      paint.color = color.withValues(alpha: opacity);
      canvas.drawCircle(
        Offset(step * (i + .5), size.height / 2),
        step / 3,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_Dots oldDelegate) =>
      color != oldDelegate.color || phase != oldDelegate.phase;
}
