import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';

/// AURA Spatial 1.0. Shared visual primitives; no Matrix behavior.
abstract final class SpatialTokens {
  static const ink = Color(0xFF253143);
  static const muted = Color(0xFF526378);
  static const accent = Color(0xFF245FBD);
  static const outgoing = Color(0xFF315F9D);
  static const unread = Color(0xFF3267AD);
  static const header = Color(0x70FFFFFF);
  static const panel = Color(0x65FFFFFF);
  static const navigation = Color(0x91FFFFFF);
  static const composer = Color(0xA0FFFFFF);
  static const incoming = Color(0xC9FFFFFF);
  static const thread = Color(0x28FFFFFF);
  static const settings = Color(0x45FFFFFF);
  static const group = Color(0x85FFFFFF);
  static const heading = TextStyle(
    fontSize: 30,
    fontWeight: FontWeight.w700,
    letterSpacing: -1,
    height: 1.15,
  );
  static double spacing(double width) => width <= 360 ? 7 : gap;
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
  Widget build(BuildContext context) {
    if (Theme.of(context).brightness == Brightness.dark ||
        MediaQuery.highContrastOf(context)) {
      return ColoredBox(
        color: Theme.of(context).colorScheme.surface,
        child: child,
      );
    }
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment(-.47, -1),
          end: Alignment(.47, 1),
          colors: [Color(0xFFC6D6E5), Color(0xFFE5DCD4)],
          stops: [0, .8],
        ),
      ),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(.9, -.2),
            radius: .81,
            transform: _Ellipse(Alignment(.9, -.2), .6 / .95),
            colors: [Color(0xFF91B7D4), Color(0x0091B7D4)],
          ),
        ),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(-.76, -.8),
              radius: .60,
              transform: _Ellipse(Alignment(-.76, -.8)),
              colors: [Color(0xFFE5D8F3), Color(0x00E5D8F3)],
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

// CSS radial ellipses scale independently along each axis.
class _Ellipse extends GradientTransform {
  const _Ellipse(this.center, [this.aspect = 1]);
  final double aspect;
  final Alignment center;
  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    final origin = center.withinRect(bounds);
    final x = bounds.width / bounds.shortestSide;
    final y = aspect * bounds.height / bounds.shortestSide;
    return Matrix4.diagonal3Values(x, y, 1)
      ..setTranslationRaw(origin.dx * (1 - x), origin.dy * (1 - y), 0);
  }
}

class SpatialSurface extends StatelessWidget {
  const SpatialSurface({
    required this.child,
    this.radius = 28,
    this.tint = SpatialTokens.panel,
    this.sigma = 9,
    // Under the glass there is only a smooth gradient. Avoid an offscreen
    // backdrop pass by default. Live glass remains available for comparison.
    this.blur = const bool.fromEnvironment('AURA_LIVE_GLASS'),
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
    final theme = Theme.of(context);
    final matte = MediaQuery.highContrastOf(context);
    final border = switch (tint) {
      SpatialTokens.navigation => 176,
      SpatialTokens.composer => 192,
      SpatialTokens.thread => 96,
      SpatialTokens.panel => 156,
      _ => 160,
    };
    final dark = theme.brightness == Brightness.dark;
    final surface = DecoratedBox(
      decoration: BoxDecoration(
        color: matte
            ? theme.colorScheme.surfaceContainer
            : dark
            ? theme.colorScheme.surfaceContainerHigh.withAlpha(215)
            : tint,
        borderRadius: shape,
        border: Border.all(color: Colors.white.withAlpha(dark ? 35 : border)),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Padding(padding: padding, child: child),
      ),
    );
    final nav = tint == SpatialTokens.navigation;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: shape,
        boxShadow: [
          if (!matte && (nav || tint == SpatialTokens.header))
            BoxShadow(
              color: nav ? const Color(0x1935475B) : const Color(0x0C34455B),
              blurRadius: 24,
              offset: Offset(0, nav ? 8 : 6),
            ),
        ],
      ),
      child: ClipRRect(
        borderRadius: shape,
        child:
            blur && !matte && !dark && !MediaQuery.disableAnimationsOf(context)
            ? BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
                child: surface,
              )
            : surface,
      ),
    );
  }
}
