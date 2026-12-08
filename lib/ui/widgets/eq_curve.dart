import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../domain/models.dart';

const double kEqMax = kEqMaxGain;

/// Forma aproximada de cada preset de fábrica, solo para dibujarlo.
const Map<EqPreset, List<double>> kPresetShapes = {
  EqPreset.defaultEq: [0, 0, 0, 0, 0],
  EqPreset.vocal: [-4, 0, 6, 6, 2],
  EqPreset.rock: [8, 2, -2, 4, 8],
  EqPreset.classical: [4, 0, -2, 2, 6],
  EqPreset.pop: [-2, 4, 6, 2, -2],
  EqPreset.bass: [10, 6, 0, 0, 0],
  EqPreset.subwoofer: [12, 4, -2, 0, 0],
  EqPreset.soft: [2, 2, 0, -4, -6],
  EqPreset.outdoor: [6, 2, 2, 6, 4],
};

String freqLabel(int hz) => hz >= 1000 ? '${hz ~/ 1000}k' : '$hz';

/// Curva suave que pasa por los puntos (Catmull-Rom), plana hasta los bordes.
Path _curve(List<Offset> pts, double width) {
  final path = Path()
    ..moveTo(0, pts.first.dy)
    ..lineTo(pts.first.dx, pts.first.dy);
  for (var i = 0; i < pts.length - 1; i++) {
    final p0 = i == 0 ? pts[i] : pts[i - 1];
    final p1 = pts[i];
    final p2 = pts[i + 1];
    final p3 = i + 2 < pts.length ? pts[i + 2] : p2;
    final c1 = p1 + (p2 - p0) / 6;
    final c2 = p2 - (p3 - p1) / 6;
    path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
  }
  return path..lineTo(width, pts.last.dy);
}

class _CurvePainter extends CustomPainter {
  _CurvePainter({
    required this.gains,
    required this.color,
    required this.accent,
    required this.grid,
    required this.labelColor,
    this.freqs,
    this.showPoints = false,
    this.active,
    this.padX = 0,
    this.padY = 0,
    this.bottomLabels = 0,
  });

  final List<double> gains;
  final Color color;
  final Color accent;
  final Color grid;
  final Color labelColor;
  final List<int>? freqs;
  final bool showPoints;
  final int? active;
  final double padX;
  final double padY;
  final double bottomLabels;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height - bottomLabels;
    final mid = h / 2;
    final amp = mid - padY;
    double y(double g) => mid - g / kEqMax * amp;
    final n = gains.length;
    final step = (size.width - 2 * padX) / (n - 1);
    final pts = [for (var i = 0; i < n; i++) Offset(padX + i * step, y(gains[i]))];

    // Rejilla: 0 dB marcado, ±3 y ±6 suaves.
    final gp = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (final g in [-kEqMax, -kEqMax / 2, kEqMax / 2, kEqMax]) {
      if (padY == 0 && g.abs() == kEqMax) continue;
      canvas.drawLine(Offset(0, y(g)), Offset(size.width, y(g)), gp);
    }
    canvas.drawLine(Offset(0, mid), Offset(size.width, mid), gp..strokeWidth = 1.5);
    if (showPoints) {
      for (final p in pts) {
        canvas.drawLine(Offset(p.dx, y(kEqMax)), Offset(p.dx, y(-kEqMax)), gp..strokeWidth = 1);
      }
    }

    final line = _curve(pts, size.width);
    final fill = Path.from(line)
      ..lineTo(size.width, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.35), color.withValues(alpha: 0.0)],
        ).createShader(Rect.fromLTWH(0, 0, size.width, h)),
    );
    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = showPoints ? 3.5 : 2.5
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(colors: [color, accent])
            .createShader(Rect.fromLTWH(0, 0, size.width, h)),
    );

    if (!showPoints) return;
    for (var i = 0; i < n; i++) {
      final on = i == active;
      canvas.drawCircle(
          pts[i], on ? 16 : 11, Paint()..color = color.withValues(alpha: on ? 0.25 : 0.15));
      canvas.drawCircle(pts[i], on ? 9 : 7, Paint()..color = Colors.white);
      canvas.drawCircle(
          pts[i],
          on ? 9 : 7,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = Color.lerp(color, accent, i / (n - 1))!);

      final g = gains[i].round();
      _text(canvas, '${g > 0 ? '+' : ''}$g', pts[i] + Offset(0, gains[i] >= 0 ? -26 : 26),
          TextStyle(color: labelColor, fontSize: 10, fontWeight: FontWeight.w700));
      if (freqs != null) {
        _text(canvas, freqLabel(freqs![i]), Offset(pts[i].dx, size.height - bottomLabels / 2),
            TextStyle(color: labelColor.withValues(alpha: 0.7), fontSize: 10));
      }
    }
  }

  void _text(Canvas canvas, String s, Offset center, TextStyle style) {
    final tp = TextPainter(text: TextSpan(text: s, style: style), textDirection: TextDirection.ltr)
      ..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(_CurvePainter o) =>
      o.gains != gains || o.active != active || o.color != color || o.grid != grid;
}

/// Miniatura de una curva de EQ (para las tarjetas de presets).
class EqCurvePreview extends StatelessWidget {
  const EqCurvePreview({super.key, required this.gains, this.color, this.accent});
  final List<double> gains;
  final Color? color;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: color ?? cs.primary),
      duration: const Duration(milliseconds: 250),
      builder: (_, c, __) => CustomPaint(
        size: Size.infinite,
        painter: _CurvePainter(
          gains: gains,
          color: c!,
          accent: accent ?? cs.secondary,
          grid: (color ?? cs.onSurface).withValues(alpha: 0.12),
          labelColor: cs.onSurface,
          padX: 6,
          padY: 4,
        ),
      ),
    );
  }
}

/// Editor de EQ: se arrastra cada punto de la curva arriba o abajo.
class EqCurveEditor extends StatefulWidget {
  const EqCurveEditor({super.key, required this.bands, required this.onChanged});
  final List<EqBand> bands;
  final void Function(int band, double gain) onChanged;

  @override
  State<EqCurveEditor> createState() => _EqCurveEditorState();
}

class _EqCurveEditorState extends State<EqCurveEditor> with SingleTickerProviderStateMixin {
  late final AnimationController _anim =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 450), value: 1);
  late List<double> _from = _target;
  int? _active;

  static const _padX = 28.0;
  static const _padY = 34.0;
  static const _labels = 28.0;

  List<double> get _target => [for (final b in widget.bands) b.gain];

  List<double> get _shown {
    final k = Curves.easeOutCubic.transform(_anim.value);
    final t = _target;
    return [for (var i = 0; i < t.length; i++) lerpDouble(_from[i], t[i], k)!];
  }

  @override
  void didUpdateWidget(EqCurveEditor old) {
    super.didUpdateWidget(old);
    final before = [for (final b in old.bands) b.gain];
    if (_active == null && !_same(before, _target)) {
      // Cambio desde fuera (restablecer, preset): animar la curva.
      _from = before;
      _anim.forward(from: 0);
    }
  }

  bool _same(List<double> a, List<double> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  int _bandAt(double x, double width) {
    final n = widget.bands.length;
    final step = (width - 2 * _padX) / (n - 1);
    return ((x - _padX) / step).round().clamp(0, n - 1);
  }

  void _setFromY(double dy, double height) {
    final i = _active;
    if (i == null) return;
    final mid = (height - _labels) / 2;
    final amp = mid - _padY;
    final g = ((mid - dy) / amp * kEqMax).roundToDouble().clamp(-kEqMax, kEqMax);
    if (g != widget.bands[i].gain) {
      HapticFeedback.selectionClick();
      widget.onChanged(i, g);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return LayoutBuilder(builder: (context, box) {
      final size = Size(box.maxWidth, box.maxHeight);
      void start(Offset p) {
        setState(() => _active = _bandAt(p.dx, size.width));
        _anim.value = 1;
        _setFromY(p.dy, size.height);
      }

      void end() => setState(() => _active = null);

      return GestureDetector(
        onPanStart: (d) => start(d.localPosition),
        onPanUpdate: (d) => _setFromY(d.localPosition.dy, size.height),
        onPanEnd: (_) => end(),
        onPanCancel: end,
        onTapDown: (d) => start(d.localPosition),
        onTapUp: (_) => end(),
        child: AnimatedBuilder(
          animation: _anim,
          builder: (_, __) => CustomPaint(
            size: size,
            painter: _CurvePainter(
              gains: _shown,
              color: cs.primary,
              accent: cs.secondary,
              grid: cs.onSurface.withValues(alpha: 0.08),
              labelColor: cs.onSurface,
              freqs: [for (final b in widget.bands) b.frequency],
              showPoints: true,
              active: _active,
              padX: _padX,
              padY: _padY,
              bottomLabels: _labels,
            ),
          ),
        ),
      );
    });
  }
}
