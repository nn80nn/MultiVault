import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The patterned tortoise used on vault covers.
class Tortoise extends StatefulWidget {
  const Tortoise({super.key});

  @override
  State<Tortoise> createState() => _TortoiseState();
}

class _TortoiseState extends State<Tortoise>
    with SingleTickerProviderStateMixin {
  late final _walk = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 5),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _walk.value = 1;
    } else if (!_walk.isAnimating && !_walk.isCompleted) {
      _walk.forward();
    }
  }

  @override
  void dispose() {
    _walk.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(painter: _TortoisePainter(_walk), size: Size.infinite),
  );
}

class _TortoisePainter extends CustomPainter {
  _TortoisePainter(this.walk) : super(repaint: walk);
  final Animation<double> walk;

  @override
  void paint(Canvas c, Size size) {
    final scale = math.min(size.width / 334, size.height / 220);
    c.save();
    c.translate(size.width / 2, size.height * .55);
    c.scale(scale);
    final phase = walk.value * math.pi * 6;
    c.translate(-238 + 9 * walk.value, -214 + 1.6 * math.sin(phase));
    Paint ink(int rgb) => Paint()..color = Color(0xff000000 | rgb);
    void line(Path p, int rgb, double width) => c.drawPath(
      p,
      ink(rgb)
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round,
    );
    void fill(Path p, int rgb) => c.drawPath(p, ink(rgb));
    void oval(double x, double y, double w, double h, int rgb) => c.drawOval(
      Rect.fromCenter(center: Offset(x, y), width: w, height: h),
      ink(rgb),
    );
    const deep = 0x203d32;
    void foot(double x, double angle, int shade) {
      c.save();
      c.translate(x, 249);
      c.rotate(angle);
      fill(
        Path()
          ..moveTo(-13, -12)
          ..quadraticBezierTo(-19, 11, -22, 27)
          ..quadraticBezierTo(-16, 33, 3, 28)
          ..lineTo(14, -7)
          ..close(),
        shade,
      );
      for (var i = 0; i < 3; i++) {
        line(
          Path()
            ..moveTo(-16 + i * 5, 26)
            ..lineTo(-14 + i * 5, 21),
          0x92a175,
          1.3,
        );
      }
      c.restore();
    }

    final stride = .18 * math.sin(phase);
    foot(184, -stride, deep);
    foot(282, stride, deep);
    fill(
      Path()
        ..moveTo(125, 244)
        ..lineTo(98, 250)
        ..quadraticBezierTo(108, 255, 140, 251)
        ..quadraticBezierTo(227, 285, 297, 253)
        ..quadraticBezierTo(315, 249, 331, 229)
        ..quadraticBezierTo(369, 228, 367, 211)
        ..quadraticBezierTo(363, 193, 341, 195)
        ..quadraticBezierTo(326, 196, 318, 208)
        ..lineTo(291, 221)
        ..close(),
      0x798c5f,
    );
    oval(351, 205, 6, 6, deep);
    oval(352, 204, 1.6, 1.6, 0xffefd0);
    line(
      Path()
        ..moveTo(347, 218)
        ..quadraticBezierTo(356, 219, 363, 214),
      deep,
      1.6,
    );
    foot(155, stride, 0x536e50);
    foot(292, -stride, 0x536e50);
    final dome = Path()
      ..moveTo(113, 244)
      ..cubicTo(119, 193, 156, 145, 211, 143)
      ..cubicTo(263, 138, 301, 174, 314, 232)
      ..quadraticBezierTo(236, 273, 113, 244)
      ..close();
    fill(dome, 0x425d44);
    c.save();
    c.clipPath(dome);
    const plates = <(int, List<Offset>)>[
      (
        0x83945d,
        [
          Offset(114, 180),
          Offset(149, 156),
          Offset(171, 170),
          Offset(161, 195),
          Offset(128, 205),
        ],
      ),
      (
        0xb4b477,
        [
          Offset(149, 156),
          Offset(180, 135),
          Offset(211, 140),
          Offset(211, 159),
          Offset(171, 170),
        ],
      ),
      (
        0x9da76a,
        [
          Offset(211, 140),
          Offset(248, 135),
          Offset(274, 158),
          Offset(249, 175),
          Offset(211, 159),
        ],
      ),
      (
        0x84965e,
        [
          Offset(274, 158),
          Offset(313, 186),
          Offset(299, 202),
          Offset(270, 200),
          Offset(249, 175),
        ],
      ),
      (
        0x80915c,
        [
          Offset(128, 205),
          Offset(161, 195),
          Offset(176, 218),
          Offset(158, 239),
          Offset(122, 232),
        ],
      ),
      (
        0xa5ad71,
        [
          Offset(171, 170),
          Offset(211, 159),
          Offset(231, 182),
          Offset(217, 208),
          Offset(176, 218),
          Offset(161, 195),
        ],
      ),
      (
        0x91a16b,
        [
          Offset(231, 182),
          Offset(249, 175),
          Offset(270, 200),
          Offset(261, 225),
          Offset(229, 234),
          Offset(217, 208),
        ],
      ),
      (
        0x71895a,
        [
          Offset(270, 200),
          Offset(299, 202),
          Offset(320, 220),
          Offset(299, 238),
          Offset(261, 225),
        ],
      ),
      (
        0x667f55,
        [
          Offset(176, 218),
          Offset(217, 208),
          Offset(229, 234),
          Offset(210, 254),
          Offset(158, 239),
        ],
      ),
    ];
    for (final (shade, points) in plates) {
      final center = points.reduce((a, b) => a + b) / points.length.toDouble();
      Path ring(double factor) => Path()
        ..addPolygon(
          points.map((p) => Offset.lerp(center, p, factor)!).toList(),
          true,
        );
      fill(ring(.98), shade);
      for (final f in [.81, .64, .47]) {
        line(ring(f), 0x627a52, .75);
      }
    }
    c.restore();
    line(dome, deep, 2.4);
    line(
      Path()
        ..moveTo(114, 240)
        ..quadraticBezierTo(222, 266, 312, 228),
      0xb9b483,
      3,
    );
    c.restore();
  }

  @override
  bool shouldRepaint(_TortoisePainter oldDelegate) => oldDelegate.walk != walk;
}

/// Concentric shell plates at the ends of wide controls and section headers.
class ShellPattern extends CustomPainter {
  const ShellPattern(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 160) return;
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (final x in [0.0, size.width]) {
      final center = Offset(x, size.height * .52);
      for (final radius in [14.0, 20.0, 28.0, 40.0]) {
        final corners = List.generate(6, (i) {
          final angle = math.pi * (i / 3 + .1);
          return center +
              Offset(math.cos(angle) * radius, math.sin(angle) * radius);
        });
        canvas.drawPath(Path()..addPolygon(corners, true), pen);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(ShellPattern oldDelegate) => oldDelegate.color != color;
}
