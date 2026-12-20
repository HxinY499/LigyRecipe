import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

const journalFont = 'ZCOOLKuaiLe';

/// The paper stays still while the entries scroll over it.
class JournalPaper extends StatelessWidget {
  const JournalPaper({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    if (colors.hasWallpaper) return child;
    return CustomPaint(
      painter: _GridPainter(
        colors.isDark ? const Color(0x0CFFDBAC) : const Color(0x12AD7F48),
      ),
      child: child,
    );
  }
}

class _GridPainter extends CustomPainter {
  const _GridPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 0.8;
    for (var x = 0.5; x < size.width; x += 18) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = 0.5; y < size.height; y += 18) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_GridPainter oldDelegate) => color != oldDelegate.color;
}

class JournalHeading extends StatelessWidget {
  const JournalHeading(this.label, {super.key, this.size = 22});

  final String label;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Align(
      alignment: Alignment.centerLeft,
      widthFactor: 1,
      child: Stack(
        children: [
          Positioned(
            bottom: 2,
            left: 0,
            right: 0,
            child: Transform.rotate(
              angle: -0.035,
              child: Container(
                height: size * .32,
                decoration: BoxDecoration(
                  color: colors.isDark
                      ? const Color(0xFF885325)
                      : const Color(0xFFFFDA81),
                  borderRadius: const BorderRadius.all(
                    Radius.elliptical(20, 5),
                  ),
                ),
              ),
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontFamily: journalFont,
              fontSize: size,
              height: 1.22,
              color: colors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class JournalDivider extends StatelessWidget {
  const JournalDivider({super.key});

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size(double.infinity, 1),
    painter: _DashPainter(context.colors.muted.withValues(alpha: .38)),
  );
}

class _DashPainter extends CustomPainter {
  const _DashPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (var x = 0.0; x + 4 <= size.width; x += 7) {
      canvas.drawLine(Offset(x, .5), Offset(x + 4, .5), paint);
    }
  }

  @override
  bool shouldRepaint(_DashPainter oldDelegate) => oldDelegate.color != color;
}

/// A photo print. Reserve a little space above it for the tape.
class JournalPhoto extends StatelessWidget {
  const JournalPhoto({
    super.key,
    required this.child,
    this.index = 0,
    this.large = false,
  });

  final Widget child;
  final int index;
  final bool large;

  static const _tapes = [
    Color(0xFFF6BE7D),
    Color(0xFFA9BF8E),
    Color(0xFFE9A49D),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final tilt = index.isEven ? -0.06 : 0.05;
    return Transform.rotate(
      angle: large ? -0.014 : tilt,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(3),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x20562C1A),
                  offset: Offset(0, 2),
                  blurRadius: 5,
                ),
                BoxShadow(
                  color: Color(0x10562C1A),
                  blurRadius: 1,
                  spreadRadius: 0.5,
                ),
              ],
            ),
            padding: large
                ? const EdgeInsets.fromLTRB(8, 8, 8, 15)
                : const EdgeInsets.fromLTRB(6, 6, 6, 11),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: child,
            ),
          ),
          Positioned(
            top: large ? -7 : -5,
            left: 0,
            right: 0,
            child: Center(
              child: Transform.rotate(
                angle: large ? -0.05 : -tilt * 2.5,
                child: CustomPaint(
                  size: large ? const Size(84, 19) : const Size(48, 14),
                  painter: _TapePainter(_tapes[index % _tapes.length]),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TapePainter extends CustomPainter {
  const _TapePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final tape = Path()
      ..lineTo(w, 0)
      ..lineTo(w - 2, h / 3)
      ..lineTo(w, 2 * h / 3)
      ..lineTo(w - 2, h)
      ..lineTo(0, h)
      ..lineTo(2, 2 * h / 3)
      ..lineTo(0, h / 3)
      ..lineTo(2, 0)
      ..close();
    canvas.drawPath(tape, Paint()..color = color.withValues(alpha: .9));
    final stripe = Paint()..color = const Color(0x50FFFBEF);
    for (var x = 3.0; x + 5 < w; x += 10) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 5, h), stripe);
    }
  }

  @override
  bool shouldRepaint(_TapePainter oldDelegate) => oldDelegate.color != color;
}
