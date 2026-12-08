import 'package:flutter/material.dart';

/// Ilustración vectorial propia de unos audífonos de diadema blancos, al
/// estilo del Haylou S40 (vista frontal: diadema acolchada, deslizadores
/// metálicos y copas ovaladas con almohadillas gris claro).
class S40Art extends StatelessWidget {
  const S40Art({super.key, this.size = 150, this.dimmed = false});
  final double size;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: dimmed ? 0.65 : 1,
      duration: const Duration(milliseconds: 400),
      child: CustomPaint(size: Size(size, size * 1.02), painter: _S40Painter()),
    );
  }
}

class _S40Painter extends CustomPainter {
  static const _white = Color(0xFFFBFBF9);
  static const _shade = Color(0xFFE3E5E8);
  static const _shadow = Color(0xFFC9CDD3);
  static const _cushion = Color(0xFFD5D8DD);
  static const _cushionDark = Color(0xFFB9BEC6);
  static const _metal = Color(0xFFCDD3DB);

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final cx = w / 2;

    // Sombra suave en el suelo.
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, h * 0.97), width: w * 0.8, height: h * 0.06),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );

    // Diadema exterior (blanca) con su almohadilla interior gris.
    final bandRect = Rect.fromLTRB(w * 0.13, h * 0.04, w * 0.87, h * 0.86);
    final band = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w * 0.085
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [_white, _shade],
      ).createShader(bandRect);
    canvas.drawArc(bandRect, 3.42, 2.58, false, band);
    final padRect = bandRect.deflate(w * 0.05);
    canvas.drawArc(
      padRect,
      3.62,
      2.18,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = w * 0.035
        ..color = _cushion,
    );
    // Brillo de la diadema.
    canvas.drawArc(
      bandRect.deflate(-w * 0.02),
      4.25,
      0.9,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = w * 0.012
        ..color = Colors.white,
    );

    for (final side in [-1.0, 1.0]) {
      final x = cx + side * w * 0.355;
      // Deslizador metálico.
      final slider = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(x, h * 0.40), width: w * 0.035, height: h * 0.16),
        Radius.circular(w * 0.02),
      );
      canvas.drawRRect(
        slider,
        Paint()
          ..shader = const LinearGradient(colors: [Color(0xFFEEF1F4), _metal, Color(0xFFA9B1BC)])
              .createShader(slider.outerRect),
      );

      // Horquilla.
      final yoke = Path()
        ..moveTo(x - w * 0.03, h * 0.47)
        ..quadraticBezierTo(x, h * 0.44, x + w * 0.03, h * 0.47)
        ..lineTo(x + w * 0.025, h * 0.53)
        ..lineTo(x - w * 0.025, h * 0.53)
        ..close();
      canvas.drawPath(yoke, Paint()..color = _shade);

      // Almohadilla (lado interior, hacia el centro).
      final cushion = Rect.fromCenter(
          center: Offset(x - side * w * 0.055, h * 0.70), width: w * 0.14, height: h * 0.36);
      canvas.drawRRect(
        RRect.fromRectAndRadius(cushion, Radius.circular(w * 0.07)),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: const [_cushion, _cushionDark],
          ).createShader(cushion),
      );

      // Copa exterior blanca, ovalada.
      final cup = Rect.fromCenter(center: Offset(x, h * 0.70), width: w * 0.2, height: h * 0.40);
      final cupR = RRect.fromRectAndRadius(cup, Radius.circular(w * 0.1));
      canvas.drawRRect(
        cupR.shift(Offset(0, h * 0.008)),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.12)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
      canvas.drawRRect(
        cupR,
        Paint()
          ..shader = LinearGradient(
            begin: side < 0 ? Alignment.centerLeft : Alignment.centerRight,
            end: side < 0 ? Alignment.centerRight : Alignment.centerLeft,
            colors: const [_shadow, _white, _white, _shade],
            stops: const [0, 0.35, 0.7, 1],
          ).createShader(cup),
      );
      // Unión copa-almohadilla (línea fina).
      final seamX = x - side * w * 0.088;
      canvas.drawLine(
        Offset(seamX, cup.top + h * 0.06),
        Offset(seamX, cup.bottom - h * 0.06),
        Paint()
          ..color = _cushionDark.withValues(alpha: 0.6)
          ..strokeWidth = 1,
      );
      // Brillo vertical.
      canvas.drawLine(
        Offset(x + side * w * 0.035, cup.top + h * 0.08),
        Offset(x + side * w * 0.035, cup.bottom - h * 0.12),
        Paint()
          ..color = Colors.white
          ..strokeWidth = w * 0.012
          ..strokeCap = StrokeCap.round,
      );
      // Botones en la copa derecha (como el S40: controles en el lateral).
      if (side > 0) {
        for (final dy in [-0.05, 0.0, 0.05]) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                  center: Offset(cup.right - w * 0.004, h * (0.70 + dy)),
                  width: w * 0.012,
                  height: h * 0.03),
              Radius.circular(w * 0.006),
            ),
            Paint()..color = _shadow,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_S40Painter old) => false;
}
