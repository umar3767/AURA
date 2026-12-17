// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

enum AuraLogoStyle { mark, monochrome, tile }

/// Identity 11. Never a fallback for a missing account or room avatar.
class AuraLogo extends StatelessWidget {
  const AuraLogo({
    required this.size,
    this.style = AuraLogoStyle.mark,
    this.decorative = false,
    super.key,
  });

  final double size;
  final AuraLogoStyle style;
  final bool decorative;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Image.asset(
      switch (style) {
        AuraLogoStyle.mark => 'assets/logo/mini/logo_mini.png',
        AuraLogoStyle.monochrome => 'assets/logo/mini/logo_mono_mini.png',
        AuraLogoStyle.tile => 'assets/logo/mini/logo_tile.png',
      },
      width: size,
      height: size,
      filterQuality: FilterQuality.medium,
      color: style == AuraLogoStyle.monochrome
          ? (dark ? Colors.white : const Color(0xFF253143))
          : null,
      excludeFromSemantics: decorative,
      semanticLabel: decorative ? null : 'AURA',
    );
  }
}
