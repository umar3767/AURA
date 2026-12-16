import 'dart:ui' as ui;
import 'package:flutter/material.dart';

/// AURA Spatial 1.0. Shared visual primitives; no Matrix behavior.
abstract final class SpatialTokens {
  static const ink = Color(0xFF253143);
  static const muted = Color(0xFF526378);
  static const accent = Color(0xFF245FBD);
  static const outgoing = Color(0xFF315F9D);
  static const unread = Color(0xFF3267AD);
  static const header = Color(0x70FFFFFF);
  static const panel = Color(0x66FFFFFF);
  static const navigation = Color(0x91FFFFFF);
  static const composer = Color(0xA1FFFFFF);
  static const incoming = Color(0xC9FFFFFF);
  static const gap = 10.0;
  static const inset = 12.0;
  static const avatar = 52.0;
  static const rowHeight = 76.0;
  static double outerInset(double width) => width <= 360 ? 7 : inset;
}

class SpatialBackground extends StatelessWidget {
  const SpatialBackground({required this.child, super.key});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFC6D6E5), Color(0xFFE5DCD4)],
        stops: [0, .8],
      ),
    ),
    child: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(.9, -.2),
          radius: .85,
          colors: [Color(0xFF91B7D4), Color(0x0091B7D4)],
        ),
      ),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(-.76, -.8),
            radius: .65,
            colors: [Color(0xFFE5D8F3), Color(0x00E5D8F3)],
          ),
        ),
        child: child,
      ),
    ),
  );
}

class SpatialSurface extends StatelessWidget {
  const SpatialSurface({
    required this.child,
    this.radius = 28,
    this.tint = SpatialTokens.panel,
    this.sigma = 9,
    this.blur = true,
    this.padding = EdgeInsets.zero,
    super.key,
  });

  final Widget child;
  final double radius;
  final Color tint;
  final double sigma;
  final bool blur;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(radius);
    final surface = DecoratedBox(
      decoration: BoxDecoration(
        color: blur ? tint : const Color(0xFFF0F3F7),
        borderRadius: shape,
        border: Border.all(color: const Color(0x9CFFFFFF)),
      ),
      child: Padding(padding: padding, child: child),
    );
    return ClipRRect(
      borderRadius: shape,
      child: blur
          ? BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
              child: surface,
            )
          : surface,
    );
  }
}
