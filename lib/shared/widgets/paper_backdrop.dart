import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// 铺在各页后面的暖色纸底。纤维是程序画的，不使用外部插画。
class PaperBackdrop extends StatelessWidget {
  const PaperBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final dark = colors.isDark;
    return RepaintBoundary(
      child: CustomPaint(
        painter: _PaperPainter(
          base: colors.canvasBase,
          fiber: dark ? const Color(0xFF8A6854) : const Color(0xFFB08968),
          fleck: dark ? const Color(0xFF3A2A22) : const Color(0xFFFFF8F1),
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _PaperPainter extends CustomPainter {
  const _PaperPainter({
    required this.base,
    required this.fiber,
    required this.fleck,
  });

  final Color base;
  final Color fiber;
  final Color fleck;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = base);
    final random = math.Random(11);
    final stroke = Paint()..strokeCap = StrokeCap.round;
    final count = (size.width * size.height / 420).clamp(700, 2200).toInt();
    for (var i = 0; i < count; i++) {
      final x = random.nextDouble() * size.width;
      final y = random.nextDouble() * size.height;
      final length = 3 + random.nextDouble() * 16;
      final angle = (random.nextDouble() - 0.5) * 0.8;
      final tone = random.nextDouble();
      stroke
        ..strokeWidth = 0.35 + random.nextDouble() * 0.55
        ..color = Color.lerp(
          fiber,
          fleck,
          tone,
        )!.withValues(alpha: 0.09 + random.nextDouble() * 0.16);
      canvas.drawLine(
        Offset(x, y),
        Offset(x + math.cos(angle) * length, y + math.sin(angle) * length),
        stroke,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PaperPainter oldDelegate) {
    return oldDelegate.base != base ||
        oldDelegate.fiber != fiber ||
        oldDelegate.fleck != fleck;
  }
}
