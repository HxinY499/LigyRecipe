import 'package:flutter/material.dart';

enum JellyPose { chef, apron, bell, book, sleep }

/// 里格小厨的橘白猫「果冻」。
class ChefCat extends StatelessWidget {
  const ChefCat({super.key, this.size = 68, this.pose = JellyPose.chef});

  final double size;
  final JellyPose pose;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _ChefPainter(pose));
}

class _ChefPainter extends CustomPainter {
  const _ChefPainter(this.pose);
  final JellyPose pose;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 76, size.height / 76);
    canvas.translate(0, 2);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF57332A);
    const cream = Color(0xFFFFFAF0);
    void shape(Path path, [Color fill = cream]) {
      canvas.drawPath(path, Paint()..color = fill);
      canvas.drawPath(path, pen);
    }

    shape(
      Path()
        ..moveTo(15, 62)
        ..quadraticBezierTo(15, 46, 30, 43)
        ..lineTo(47, 43)
        ..quadraticBezierTo(61, 45, 61, 62)
        ..close(),
      const Color(0xFFFFCF69),
    );
    final head = Path()
      ..moveTo(15, 30)
      ..quadraticBezierTo(12, 10, 16, 11)
      ..lineTo(29, 19)
      ..quadraticBezierTo(36, 16, 44, 18)
      ..lineTo(56, 9)
      ..quadraticBezierTo(59, 8, 59, 28)
      ..cubicTo(70, 44, 56, 52, 39, 52)
      ..cubicTo(22, 52, 5, 44, 15, 30)
      ..close();
    canvas.drawPath(head, Paint()..color = const Color(0xFFFFAC4E));
    canvas.save();
    canvas.clipPath(head);
    // 白毛从鼻梁向两颊展开，缩小到首页图标时仍能看清橘白分界。
    canvas.drawPath(
      Path()
        ..moveTo(8, 36)
        ..cubicTo(26, 42, 31, 37, 35, 29)
        ..quadraticBezierTo(37, 25, 39, 29)
        ..cubicTo(43, 37, 48, 42, 66, 36)
        ..lineTo(66, 54)
        ..lineTo(8, 54)
        ..close(),
      Paint()..color = cream,
    );
    canvas.drawPath(
      Path()
        ..moveTo(17, 16)
        ..lineTo(24, 21)
        ..lineTo(18, 25)
        ..close()
        ..moveTo(55, 14)
        ..lineTo(49, 20)
        ..lineTo(56, 24)
        ..close(),
      Paint()..color = const Color(0xFFFFD0AC),
    );
    canvas.drawPath(
      Path()
        ..moveTo(28, 21)
        ..quadraticBezierTo(29, 38, 33, 22)
        ..moveTo(41, 22)
        ..quadraticBezierTo(45, 38, 46, 22)
        ..moveTo(12, 28)
        ..quadraticBezierTo(30, 33, 10, 33)
        ..moveTo(62, 28)
        ..quadraticBezierTo(44, 33, 64, 33),
      Paint()..color = const Color(0xFFD96B26),
    );
    canvas.restore();
    canvas.drawPath(head, pen);
    if (pose == JellyPose.chef || pose == JellyPose.apron) {
      shape(
        Path()
          ..moveTo(24, 23)
          ..lineTo(24, 16)
          ..cubicTo(11, 13, 25, 1, 32, 8)
          ..cubicTo(36, -1, 48, 4, 46, 10)
          ..cubicTo(58, 7, 58, 19, 48, 19)
          ..lineTo(47, 25)
          ..close(),
      );
      canvas.drawPath(
        Path()
          ..moveTo(33, 19)
          ..lineTo(33, 23)
          ..moveTo(40, 20)
          ..lineTo(39, 24),
        pen,
      );
    }
    if (pose == JellyPose.sleep) {
      canvas.drawPath(
        Path()
          ..moveTo(21, 33)
          ..quadraticBezierTo(25, 38, 29, 33)
          ..moveTo(44, 33)
          ..quadraticBezierTo(48, 38, 52, 33),
        pen,
      );
    } else {
      canvas.drawPath(
        Path()
          ..moveTo(26, 33)
          ..lineTo(26, 35)
          ..moveTo(47, 33)
          ..lineTo(47, 35),
        pen,
      );
    }
    canvas.drawPath(
      Path()
        ..moveTo(35, 37)
        ..lineTo(37, 38)
        ..lineTo(39, 37)
        ..moveTo(37, 38)
        ..quadraticBezierTo(36, 43, 32, 40)
        ..moveTo(37, 38)
        ..quadraticBezierTo(38, 43, 42, 40),
      pen,
    );
    final blush = Paint()
      ..color = const Color(0xFFF7977D)
      ..strokeWidth = 3.4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(20, 38), const Offset(24, 39), blush);
    canvas.drawLine(const Offset(49, 39), const Offset(53, 38), blush);
    if (pose == JellyPose.chef) {
      shape(
        Path()
          ..moveTo(19, 54)
          ..lineTo(8, 37)
          ..cubicTo(-5, 28, 4, 19, 11, 29)
          ..lineTo(12, 35)
          ..lineTo(23, 54)
          ..close(),
        const Color(0xFFEFB65C),
      );
      shape(
        Path()
          ..moveTo(8, 55)
          ..lineTo(62, 55)
          ..quadraticBezierTo(60, 68, 46, 68)
          ..lineTo(25, 68)
          ..quadraticBezierTo(12, 68, 8, 55)
          ..close(),
        const Color(0xFFDC6342),
      );
      canvas.drawLine(const Offset(62, 56), const Offset(73, 51), pen);
      canvas.drawLine(const Offset(8, 56), const Offset(2, 55), pen);
    } else if (pose == JellyPose.apron) {
      shape(
        Path()
          ..moveTo(25, 51)
          ..quadraticBezierTo(38, 56, 50, 51)
          ..lineTo(57, 68)
          ..quadraticBezierTo(37, 72, 18, 68)
          ..close(),
        const Color(0xFF7AB59A),
      );
      shape(
        Path()
          ..moveTo(32, 59)
          ..lineTo(44, 59)
          ..lineTo(44, 63)
          ..quadraticBezierTo(38, 69, 32, 63)
          ..close(),
      );
      shape(
        Path()
          ..moveTo(18, 55)
          ..lineTo(9, 38)
          ..quadraticBezierTo(6, 39, 4, 34)
          ..lineTo(1.5, 27)
          ..lineTo(12, 23)
          ..lineTo(16, 31)
          ..quadraticBezierTo(17, 35, 13, 36)
          ..lineTo(23, 54)
          ..close(),
        const Color(0xFFEFB65C),
      );
      canvas.drawPath(
        Path()
          ..moveTo(6, 29)
          ..lineTo(8, 33)
          ..moveTo(10, 28)
          ..lineTo(12, 32),
        pen..strokeWidth = 1.2,
      );
      pen.strokeWidth = 2.2;
    } else if (pose == JellyPose.bell) {
      shape(
        Path()
          ..moveTo(19, 52)
          ..lineTo(18, 39)
          ..lineTo(22, 38)
          ..lineTo(25, 53)
          ..close(),
        const Color(0xFFDD7547),
      );
      canvas.drawCircle(const Offset(9, 28), 3, pen);
      shape(
        Path()
          ..moveTo(2, 45)
          ..quadraticBezierTo(7, 40, 5, 37)
          ..cubicTo(1, 29, 16, 23, 19, 32)
          ..quadraticBezierTo(20, 37, 25, 38)
          ..close(),
        const Color(0xFFFFC547),
      );
      canvas.drawCircle(const Offset(14, 43), 2, Paint()..color = pen.color);
      canvas.drawPath(
        Path()
          ..moveTo(4, 21)
          ..lineTo(2, 18)
          ..moveTo(10, 20)
          ..lineTo(12, 15),
        pen..color = const Color(0xFFE49330),
      );
      pen.color = const Color(0xFF57332A);
    } else {
      final sleeping = pose == JellyPose.sleep;
      final top = sleeping ? 52.0 : 45.0;
      shape(
        Path()
          ..moveTo(10, top + 2)
          ..lineTo(64, top + 2)
          ..lineTo(65, 68)
          ..quadraticBezierTo(39, 71, 10, 68)
          ..close(),
        const Color(0xFFD65F3E),
      );
      shape(
        Path()
          ..moveTo(12, top)
          ..quadraticBezierTo(27, top - 4, 37, top + 2)
          ..quadraticBezierTo(48, top - 4, 62, top)
          ..lineTo(62, 64)
          ..quadraticBezierTo(50, 61, 37, 66)
          ..quadraticBezierTo(26, 61, 12, 64)
          ..close(),
      );
      canvas.drawLine(
        Offset(37, top + 2),
        const Offset(37, 66),
        pen..strokeWidth = 1.5,
      );
      for (final x in [22.0, 42.0]) {
        canvas.drawLine(
          Offset(x, 58),
          Offset(x + 10, 58),
          pen..color = const Color(0xFFD39762),
        );
        canvas.drawLine(Offset(x, 61), Offset(x + 6, 61), pen);
      }
      canvas.drawPath(
        Path()
          ..moveTo(48, 63)
          ..lineTo(48, 71)
          ..lineTo(51, 69)
          ..lineTo(54, 71)
          ..lineTo(54, 63)
          ..close(),
        Paint()..color = const Color(0xFF599775),
      );
      pen
        ..color = const Color(0xFF57332A)
        ..strokeWidth = 2.2;
    }
    shape(
      Path()
        ..moveTo(14, 56)
        ..quadraticBezierTo(10, 48, 17, 48)
        ..quadraticBezierTo(25, 48, 23, 56)
        ..close()
        ..moveTo(48, 56)
        ..quadraticBezierTo(46, 47, 54, 48)
        ..quadraticBezierTo(60, 48, 57, 56)
        ..close(),
    );
    if (pose == JellyPose.sleep) {
      canvas.drawPath(
        Path()
          ..moveTo(62, 21)
          ..lineTo(67, 21)
          ..lineTo(62, 26)
          ..lineTo(67, 26)
          ..moveTo(65, 8)
          ..lineTo(73, 8)
          ..lineTo(65, 16)
          ..lineTo(73, 16),
        pen..color = const Color(0xFF639681),
      );
    } else {
      canvas.drawPath(
        Path()
          ..moveTo(65, 16)
          ..lineTo(66, 26)
          ..moveTo(61, 21)
          ..lineTo(70, 20)
          ..moveTo(68, 30)
          ..lineTo(69, 35)
          ..moveTo(66, 33)
          ..lineTo(72, 32),
        pen..color = const Color(0xFFE49330),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ChefPainter oldDelegate) => oldDelegate.pose != pose;
}
