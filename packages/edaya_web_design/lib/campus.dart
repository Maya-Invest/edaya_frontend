import 'dart:math' as math;
import 'package:edaya_shared/design.dart';
import 'package:flutter/material.dart';

/// A school elevation built from the app's brand colors. The form remains
/// independent of the artwork and scrolls on its own on short displays.
class Campus extends StatelessWidget {
  const Campus({super.key, this.label = 'Admin'});
  final String label;
  @override
  Widget build(BuildContext context) => ColoredBox(
    color: EdayaTokens.darkBackground,
    child: Stack(
      fit: StackFit.expand,
      children: [
        const ExcludeSemantics(child: CustomPaint(painter: _CampusPainter())),
        Align(
          alignment: Alignment.topLeft,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Row(
                children: [
                  const EdayaBrandLogo(white: true, width: 152),
                  Flexible(
                    child: Text(
                      label,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: EdayaTokens.darkForeground,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _CampusPainter extends CustomPainter {
  const _CampusPainter();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    const ink = EdayaTokens.darkBackground,
        blue = EdayaTokens.lightPrimary,
        shade = EdayaTokens.darkPrimaryContainer,
        sky = EdayaTokens.darkPrimary,
        paper = EdayaTokens.lightPrimaryContainer,
        sun = EdayaTokens.lightBrandAmber;
    final scale = math.min(size.width / 600, size.height / 650);
    canvas.translate((size.width - 600 * scale) / 2, size.height - 600 * scale);
    canvas.scale(scale);
    final brush = Paint();
    void block(double x, double y, double w, double h, Color color) =>
        canvas.drawRect(Rect.fromLTWH(x, y, w, h), brush..color = color);
    void disc(double x, double y, double r, Color color) =>
        canvas.drawCircle(Offset(x, y), r, brush..color = color);
    void roof(double x, double y, double w, double h, Color color) =>
        canvas.drawPath(
          Path()
            ..moveTo(x, y)
            ..relativeLineTo(w / 2, -h)
            ..relativeLineTo(w / 2, h)
            ..close(),
          brush..color = color,
        );

    // The concentric bands frame the clock tower.
    for (final (radius, tint) in [(374.0, .10), (308.0, .18), (242.0, .28)]) {
      disc(300, 386, radius, blue.withValues(alpha: tint));
    }
    disc(437, 166, 43, sun);
    for (final (x, y) in [(94.0, 138.0), (145.0, 104.0), (503.0, 242.0)]) {
      canvas.drawPath(
        Path()
          ..moveTo(x, y)
          ..relativeQuadraticBezierTo(8, -1, 14, 8)
          ..relativeQuadraticBezierTo(6, -10, 16, -10),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.8
          ..strokeCap = StrokeCap.round
          ..color = paper,
      );
    }
    for (final (x, y) in [
      (0.0, 343.0),
      (52.0, 284.0),
      (126.0, 321.0),
      (382.0, 285.0),
      (465.0, 265.0),
      (542.0, 310.0),
    ]) {
      block(x, y, 80, 456 - y, shade);
      for (var j = 0; j < 3; j++) {
        block(x + 12 + 17 * j, y + 17, 7, 12, sky.withValues(alpha: .4));
      }
    }
    block(59, 329, 482, 142, blue);
    block(48, 318, 504, 12, sky);
    block(58, 330, 484, 8, shade);
    for (var i = 0; i < 12; i++) {
      for (final y in [353.0, 411.0]) {
        final x = 76.0 + i * 38.5;
        block(x, y, 24, 36, shade);
        block(x, y, 21, 32, i % 5 == 0 ? paper : sky);
        block(x, y + 10, 21, 3, shade);
      }
    }
    block(218, 263, 164, 208, sky);
    block(218, 263, 164, 14, blue);
    block(237, 293, 126, 178, shade);
    for (var i = 0; i < 4; i++) {
      block(236 + i * 38, 291, 14, 180, paper);
    }
    disc(300, 400, 28, ink);
    block(272, 400, 56, 71, ink);
    block(298, 379, 4, 92, shade);
    block(298, 137, 4, 78, paper);
    canvas.drawPath(
      Path()
        ..moveTo(302, 138)
        ..relativeLineTo(50, 13)
        ..relativeLineTo(-50, 15)
        ..close(),
      brush..color = sun,
    );
    roof(195, 261, 210, 78, paper);
    block(195, 260, 210, 7, paper);
    disc(300, 231, 24, shade);
    disc(300, 231, 19, paper);
    block(298, 216, 4, 17, ink);
    block(300, 229, 11, 4, ink);
    for (var i = 0; i < 4; i++) {
      block(
        216 - i * 8,
        467.0 + 8 * i,
        168.0 + 16 * i,
        8,
        i.isEven ? paper : sky,
      );
    }
    for (final x in [46.0, 128.0, 472.0, 554.0]) {
      final top = x == 46 || x == 554 ? 312.0 : 366.0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(x - 29, top, x + 29, 453),
          const Radius.circular(30),
        ),
        brush..color = ink,
      );
      block(x - 2, top + 28, 4, 471 - top, shade);
    }
    block(-1000, 499, 2600, 106, ink);
    block(0, 495, 600, 4, sky);
    for (var i = 0; i < 3; i++) {
      block(220 + i * 28, 521 + i * 17, 160 - i * 56, 3, shade);
    }
  }

  @override
  bool shouldRepaint(_CampusPainter oldDelegate) => false;
}
