import 'package:flutter/material.dart';

/// Subtle + grid used on Quran Learning auth and signup screens.
class QuranLearningGridPainter extends CustomPainter {
  QuranLearningGridPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const spacing = 28.0;
    const arm = 3.5;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 0.8
      ..strokeCap = StrokeCap.round;
    for (var x = spacing; x < size.width; x += spacing) {
      for (var y = spacing; y < size.height; y += spacing) {
        canvas.drawLine(Offset(x - arm, y), Offset(x + arm, y), paint);
        canvas.drawLine(Offset(x, y - arm), Offset(x, y + arm), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant QuranLearningGridPainter oldDelegate) =>
      oldDelegate.color != color;
}
