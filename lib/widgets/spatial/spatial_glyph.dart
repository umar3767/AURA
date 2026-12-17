// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

enum SpatialSymbol {
  chats,
  calls,
  contacts,
  settings,
  edit,
  search,
  back,
  plus,
  send,
}

/// Outline paths from AURA_Spatial.html in their original 24-unit view box.
/// Accessible names belong to the enclosing button.
class SpatialGlyph extends StatelessWidget {
  const SpatialGlyph(this.symbol, {this.color, super.key});
  final SpatialSymbol symbol;
  final Color? color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size.square(24),
    painter: _GlyphPainter(
      symbol,
      color ??
          IconTheme.of(context).color ??
          Theme.of(context).colorScheme.onSurface,
      symbol == SpatialSymbol.back &&
          Directionality.of(context) == TextDirection.rtl,
    ),
  );
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.symbol, this.color, this.mirror);
  final SpatialSymbol symbol;
  final Color color;
  final bool mirror;

  static final _paths = <SpatialSymbol, Path>{
    SpatialSymbol.chats: Path()
      ..moveTo(21, 11.5)
      ..relativeArcToPoint(
        const Offset(-8.5, 8.5),
        radius: const Radius.circular(8.5),
      )
      ..lineTo(4, 20)
      ..lineTo(6, 16)
      ..relativeArcToPoint(
        const Offset(15, -4.5),
        radius: const Radius.circular(8.5),
        largeArc: true,
      )
      ..close(),
    SpatialSymbol.calls: Path()
      ..moveTo(7, 3)
      ..lineTo(4, 3)
      ..quadraticBezierTo(3, 3, 3, 4)
      ..cubicTo(3, 13, 11, 21, 20, 21)
      ..quadraticBezierTo(21, 21, 21, 20)
      ..lineTo(21, 17)
      ..lineTo(16, 15)
      ..lineTo(14, 17)
      ..relativeArcToPoint(
        const Offset(-7, -7),
        radius: const Radius.circular(15),
      )
      ..lineTo(9, 8)
      ..close(),
    SpatialSymbol.contacts: Path()
      ..addOval(Rect.fromCircle(center: const Offset(12, 7), radius: 4))
      ..moveTo(4, 21)
      ..lineTo(4, 19)
      ..relativeArcToPoint(
        const Offset(16, 0),
        radius: const Radius.circular(8),
      )
      ..lineTo(20, 21),
    SpatialSymbol.settings: Path()
      ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 3))
      ..moveTo(9, 3)
      ..lineTo(10, 6)
      ..lineTo(14, 6)
      ..lineTo(15, 3)
      ..lineTo(19, 5)
      ..lineTo(18, 8)
      ..lineTo(20, 11)
      ..lineTo(23, 12)
      ..lineTo(22, 16)
      ..lineTo(19, 16)
      ..lineTo(16, 19)
      ..lineTo(15, 22)
      ..lineTo(11, 21)
      ..lineTo(10, 18)
      ..lineTo(6, 17)
      ..lineTo(3, 18)
      ..lineTo(1, 14)
      ..lineTo(4, 12)
      ..lineTo(4, 8)
      ..lineTo(2, 6)
      ..lineTo(5, 3)
      ..close(),
    SpatialSymbol.edit: Path()
      ..moveTo(12, 4)
      ..lineTo(4, 4)
      ..lineTo(4, 20)
      ..lineTo(20, 20)
      ..lineTo(20, 12)
      ..moveTo(11, 13)
      ..lineTo(13, 8)
      ..lineTo(20, 1)
      ..lineTo(23, 4)
      ..lineTo(16, 11)
      ..close(),
    SpatialSymbol.search: Path()
      ..addOval(Rect.fromCircle(center: const Offset(10, 10), radius: 6))
      ..moveTo(15, 15)
      ..lineTo(20, 20),
    SpatialSymbol.back: Path()
      ..moveTo(15, 4)
      ..lineTo(7, 12)
      ..lineTo(15, 20),
    SpatialSymbol.plus: Path()
      ..moveTo(12, 4)
      ..lineTo(12, 20)
      ..moveTo(4, 12)
      ..lineTo(20, 12),
    SpatialSymbol.send: Path()
      ..moveTo(12, 20)
      ..lineTo(12, 4)
      ..moveTo(5, 11)
      ..lineTo(12, 4)
      ..lineTo(19, 11),
  };

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate((size.width - 24) / 2, (size.height - 24) / 2);
    if (mirror) {
      canvas.translate(24, 0);
      canvas.scale(-1, 1);
    }
    canvas.drawPath(
      _paths[symbol]!,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.7
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.symbol != symbol || old.color != color || old.mirror != mirror;
}
