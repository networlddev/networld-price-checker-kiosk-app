import 'dart:math' as math;
import 'package:flutter/material.dart';

const checkerWine = Color(0xFF74253E);
const checkerGold = Color(0xFFC6A166);
const checkerCanvas = Color(0xFFF9F7F4);
const checkerInk = Color(0xFF252029);
const checkerMuted = Color(0xFF777079);
const checkerLine = Color(0xFFE9E3E0);

class ScanVisual extends StatefulWidget {
  const ScanVisual({super.key});
  @override
  State<ScanVisual> createState() => _ScanVisualState();
}

class _ScanVisualState extends State<ScanVisual>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1820));
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _motion.stop();
      _motion.value = .5;
    } else if (!_motion.isAnimating) {
      _motion.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: LayoutBuilder(builder: (context, box) {
          final w = box.maxWidth, h = box.maxHeight;
          final frameW = math.min(w * .65, h * .83);
          final frameH = h * .57;
          return ClipRRect(
            borderRadius: BorderRadius.circular(32),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: const RadialGradient(
                    center: Alignment(0, -.28),
                    radius: 1.1,
                    colors: [
                      Color(0xFFFFFDFB),
                      Color(0xFFFBF5F0),
                      Color(0xFFF4EBE5)
                    ]),
                border: Border.all(color: const Color(0xFFEEE3DF)),
                borderRadius: BorderRadius.circular(32),
              ),
              child: AnimatedBuilder(
                  animation: _motion,
                  builder: (context, _) {
                    final t = Curves.easeInOut.transform(_motion.value);
                    return Stack(clipBehavior: Clip.hardEdge, children: [
                      Positioned.fill(
                          child: CustomPaint(painter: _MotifPainter())),
                      Positioned(
                          top: 26,
                          left: 28,
                          child: Row(children: [
                            const _Dot(color: checkerGold),
                            const SizedBox(width: 9),
                            Text('SCAN ZONE',
                                style: TextStyle(
                                    color: const Color(0xFF8D737A),
                                    fontSize: (w * .025).clamp(9, 12),
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.5)),
                          ])),
                      Positioned(
                          left: -w * .75,
                          bottom: -h * .06 + (-17 + 48 * t),
                          width: w * 2.5,
                          child: Transform.rotate(
                              angle: (-.45 + .9 * t) * math.pi / 180,
                              child: Image.asset(
                                  'assets/price_checker/scan_hands_0.png',
                                  fit: BoxFit.contain,
                                  excludeFromSemantics: true))),
                      Positioned(
                          left: (w - frameW) / 2,
                          top: h * .18,
                          width: frameW,
                          height: frameH,
                          child: Stack(clipBehavior: Clip.none, children: [
                            Positioned.fill(
                                child:
                                    CustomPaint(painter: _BracketsPainter())),
                            Positioned(
                                left: -8,
                                right: -8,
                                top: frameH * (.19 + .64 * t),
                                child: Container(
                                    height: 3,
                                    decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(8),
                                        gradient: const LinearGradient(colors: [
                                          Colors.transparent,
                                          checkerGold,
                                          Color(0xFFF9DFAD),
                                          checkerGold,
                                          Colors.transparent
                                        ]),
                                        boxShadow: [
                                          BoxShadow(
                                              color: checkerGold.withValues(
                                                  alpha: .4),
                                              blurRadius: 15,
                                              spreadRadius: 2)
                                        ]),
                                    child: Transform.translate(
                                        offset: const Offset(0, 3),
                                        child: OverflowBox(
                                            maxHeight: 30,
                                            alignment: Alignment.topCenter,
                                            child: Container(
                                                height: 30,
                                                decoration: BoxDecoration(
                                                    gradient: LinearGradient(
                                                        begin:
                                                            Alignment.topCenter,
                                                        end: Alignment
                                                            .bottomCenter,
                                                        colors: [
                                                      checkerGold.withValues(
                                                          alpha: .16),
                                                      Colors.transparent
                                                    ]))))))),
                          ])),
                      Positioned(
                          left: 16,
                          right: 16,
                          bottom: h * .055,
                          child: Center(
                            child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 22, vertical: 14),
                                    decoration: BoxDecoration(
                                        color: Colors.white,
                                        border: Border.all(
                                            color: const Color(0xFFEEDDDD)),
                                        borderRadius: BorderRadius.circular(80),
                                        boxShadow: [
                                          BoxShadow(
                                              color: checkerWine.withValues(
                                                  alpha: .08),
                                              blurRadius: 28,
                                              offset: const Offset(0, 12))
                                        ]),
                                    child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          _Dot(color: checkerGold, pulse: t),
                                          const SizedBox(width: 12),
                                          const Text('Scan barcode here',
                                              style: TextStyle(
                                                  color: checkerWine,
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.w800)),
                                          const SizedBox(width: 10),
                                          const Text('امسح هنا',
                                              textDirection: TextDirection.rtl,
                                              style: TextStyle(
                                                  color: Color(0xFFA7828D),
                                                  fontSize: 15)),
                                        ]))),
                          )),
                    ]);
                  }),
            ),
          );
        }),
      );
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color, this.pulse = 0});
  final Color color;
  final double pulse;
  @override
  Widget build(BuildContext context) => Container(
      width: 7,
      height: 7,
      decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
                color: color.withValues(alpha: .12),
                spreadRadius: 3 + pulse * 3)
          ]));
}

class _BracketsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = checkerWine
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round;
    final length = math.min(38.0, size.width * .15);
    for (final entry in [
      (0.0, 0.0, 1.0, 1.0),
      (size.width, 0.0, -1.0, 1.0),
      (0.0, size.height, 1.0, -1.0),
      (size.width, size.height, -1.0, -1.0)
    ]) {
      final (x, y, dx, dy) = entry;
      canvas.drawPath(
          Path()
            ..moveTo(x, y + dy * length)
            ..lineTo(x, y + dy * 12)
            ..quadraticBezierTo(x, y, x + dx * 12, y)
            ..lineTo(x + dx * length, y),
          p);
    }
  }

  @override
  bool shouldRepaint(_BracketsPainter oldDelegate) => false;
}

class _MotifPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = checkerWine.withValues(alpha: .085);
    final center = Offset(size.width / 2, size.height * .44);
    canvas.drawCircle(center, size.width * .48, paint);
    canvas.drawCircle(center, size.width * .37, paint);
    paint.color = const Color(0xFFD7BDB6).withValues(alpha: .35);
    for (double x = size.width - 170; x < size.width + 50; x += 54) {
      for (double y = -20; y < 180; y += 54) {
        canvas.drawPath(
            Path()
              ..moveTo(x + 27, y)
              ..lineTo(x + 54, y + 27)
              ..lineTo(x + 27, y + 54)
              ..lineTo(x, y + 27)
              ..close(),
            paint);
      }
    }
  }

  @override
  bool shouldRepaint(_MotifPainter oldDelegate) => false;
}
