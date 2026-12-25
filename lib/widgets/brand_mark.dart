import 'package:flutter/material.dart';

import '../core/constants.dart';

/// RepClub insignia: three rank chevrons, one for each step up.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 96});

  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(size: Size.square(size), painter: const _ChevronPainter());
  }
}

class _ChevronPainter extends CustomPainter {
  const _ChevronPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final double s = size.width;
    for (int i = 0; i < 3; i++) {
      final double y = s * (0.08 + i * 0.28);
      final Path path = Path()
        ..moveTo(s * 0.08, y + s * 0.3)
        ..lineTo(s * 0.5, y)
        ..lineTo(s * 0.92, y + s * 0.3)
        ..lineTo(s * 0.92, y + s * 0.46)
        ..lineTo(s * 0.5, y + s * 0.16)
        ..lineTo(s * 0.08, y + s * 0.46)
        ..close();
      canvas.drawPath(path, Paint()..color = i == 0 ? AppColors.lime : AppColors.textPrimary);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
