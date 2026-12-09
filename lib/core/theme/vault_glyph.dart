import 'package:flutter/material.dart';

enum VaultSymbol { search, close, key, health, settings, copy }

/// Line-work for the vault toolbar, in the same cut-corner geometry as its keys.
class VaultGlyph extends StatelessWidget {
  const VaultGlyph(this.symbol, {super.key});
  final VaultSymbol symbol;
  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    return SizedBox.square(
      dimension: theme.size ?? 22,
      child: CustomPaint(
        painter: _GlyphPainter(
          symbol,
          theme.color ?? Theme.of(context).colorScheme.onSurface,
        ),
      ),
    );
  }
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.symbol, this.color);
  final VaultSymbol symbol;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.65
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path();
    switch (symbol) {
      case VaultSymbol.search:
        path
          ..moveTo(6, 4)
          ..lineTo(12, 3)
          ..lineTo(16, 7)
          ..lineTo(16, 12)
          ..lineTo(12, 16)
          ..lineTo(6, 15)
          ..lineTo(3, 10)
          ..close()
          ..moveTo(15, 15)
          ..lineTo(21, 21)
          ..moveTo(7, 7)
          ..lineTo(10, 6);
      case VaultSymbol.close:
        path
          ..moveTo(6, 5)
          ..lineTo(19, 18)
          ..moveTo(18, 5)
          ..lineTo(5, 18);
      case VaultSymbol.key:
        path
          ..moveTo(3, 11)
          ..lineTo(3, 6)
          ..lineTo(7, 3)
          ..lineTo(12, 4)
          ..lineTo(15, 8)
          ..lineTo(14, 12)
          ..lineTo(21, 18)
          ..lineTo(18, 21)
          ..lineTo(16, 19)
          ..lineTo(16, 17)
          ..lineTo(14, 17)
          ..lineTo(10, 13)
          ..lineTo(7, 14)
          ..close()
          ..addOval(const Rect.fromLTWH(6, 6, 3, 3));
      case VaultSymbol.health:
        path
          ..moveTo(12, 2)
          ..lineTo(20, 6)
          ..lineTo(19, 14)
          ..quadraticBezierTo(18, 18, 12, 22)
          ..quadraticBezierTo(6, 18, 5, 14)
          ..lineTo(4, 6)
          ..close()
          ..moveTo(8, 12)
          ..lineTo(10, 12)
          ..lineTo(12, 8)
          ..lineTo(14, 15)
          ..lineTo(16, 11);
      case VaultSymbol.settings:
        for (final (x, y) in [(5.0, 9.0), (12.0, 15.0), (19.0, 8.0)]) {
          path
            ..moveTo(x, 3)
            ..lineTo(x, y - 3)
            ..moveTo(x, y + 3)
            ..lineTo(x, 21)
            ..moveTo(x, y - 3)
            ..lineTo(x + 2.5, y)
            ..lineTo(x, y + 3)
            ..lineTo(x - 2.5, y)
            ..close();
        }
      case VaultSymbol.copy:
        path
          ..moveTo(7, 16)
          ..lineTo(4, 16)
          ..lineTo(4, 5)
          ..lineTo(7, 2)
          ..lineTo(15, 2)
          ..lineTo(15, 5)
          ..moveTo(8, 10)
          ..lineTo(11, 7)
          ..lineTo(20, 7)
          ..lineTo(20, 20)
          ..lineTo(18, 22)
          ..lineTo(8, 22)
          ..close()
          ..moveTo(12, 12)
          ..lineTo(16, 12)
          ..moveTo(12, 15)
          ..lineTo(16, 15);
    }
    canvas.drawPath(path, pen);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      symbol != old.symbol || color != old.color;
}
