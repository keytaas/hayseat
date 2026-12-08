import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/models.dart';
import '../theme.dart';
import 's40_art.dart';

/// Portada animada: los audífonos en el centro y ondas que muestran el modo
/// (hacia dentro = ANC, hacia fuera = transparencia, etc.).
class HeroHeader extends StatefulWidget {
  const HeroHeader({
    super.key,
    required this.link,
    required this.mode,
    this.wind = false,
    this.battery,
    this.trailing,
  });
  final LinkState link;
  final int? battery;
  final bool wind;
  final AncMode mode;
  final Widget? trailing;

  @override
  State<HeroHeader> createState() => _HeroHeaderState();
}

class _HeroHeaderState extends State<HeroHeader> with SingleTickerProviderStateMixin {
  late final AnimationController _t =
      AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat();

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  String get _status => switch (widget.link) {
        LinkState.connected => 'Conectado',
        LinkState.connecting => 'Conectando…',
        LinkState.disconnected => 'Sin conectar',
      };

  String get _modeText => switch (widget.mode) {
        AncMode.off => 'Sonido normal',
        AncMode.anc => widget.wind ? 'Cancelación activa · antiviento' : 'Cancelación activa',
        AncMode.transparency => 'Escuchando el entorno',
        AncMode.adaptive => 'Se ajusta a tu entorno',
      };

  @override
  Widget build(BuildContext context) {
    final b = Theme.of(context).brightness;
    final connected = widget.link == LinkState.connected;
    return Container(
      height: 310,
      decoration: BoxDecoration(
        gradient: AppTheme.brandGradient(b),
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
            color: AppTheme.seed.withValues(alpha: b == Brightness.dark ? 0.25 : 0.35),
            blurRadius: 30,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 600),
              child: AnimatedBuilder(
                key: ValueKey('${widget.link}${widget.mode}${widget.wind}'),
                animation: _t,
                builder: (_, __) => CustomPaint(
                  size: Size.infinite,
                  painter: _WavesPainter(
                    t: _t.value,
                    mode: connected ? widget.mode : null,
                    connecting: widget.link == LinkState.connecting,
                    wind: widget.wind,
                  ),
                ),
              ),
            ),
          ),
        ),
        Align(
          alignment: const Alignment(0, -0.32),
          child: AnimatedScale(
            scale: connected ? 1 : 0.88,
            duration: const Duration(milliseconds: 500),
            curve: Curves.easeOutBack,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 500),
              switchInCurve: Curves.easeOutBack,
              transitionBuilder: (w, a) => FadeTransition(
                opacity: a,
                child: ScaleTransition(scale: Tween(begin: 0.7, end: 1.0).animate(a), child: w),
              ),
              child: connected
                  ? Stack(key: const ValueKey('s40'), alignment: Alignment.center, children: [
                      Container(
                        width: 160,
                        height: 160,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(colors: [
                            Colors.white.withValues(alpha: 0.3),
                            Colors.white.withValues(alpha: 0.0),
                          ]),
                        ),
                      ),
                      const S40Art(size: 132),
                    ])
                  : Container(
                      key: const ValueKey('icon'),
                      width: 112,
                      height: 112,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.15),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.45), width: 1.5),
                      ),
                      child: const Icon(Icons.headphones_rounded, size: 56, color: Colors.white70),
                    ),
            ),
          ),
        ),
        Positioned(
          top: 14,
          right: 14,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 400),
            transitionBuilder: (w, a) => FadeTransition(
              opacity: a,
              child: SlideTransition(
                position: Tween(begin: const Offset(0, -0.4), end: Offset.zero).animate(a),
                child: w,
              ),
            ),
            child: connected && widget.battery != null
                ? BatteryPill(key: const ValueKey('battery'), level: widget.battery!)
                : const SizedBox.shrink(),
          ),
        ),
        Positioned(
          left: 20,
          right: 20,
          bottom: 18,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: connected ? const Color(0xFF4ADE80) : Colors.white54,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(_status,
                      style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
                ]),
                const SizedBox(height: 2),
                const Text('Haylou S40',
                    style:
                        TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  child: Text(
                    connected ? _modeText : 'Toca «Buscar» para conectar',
                    key: ValueKey('$connected${widget.mode}'),
                    style: const TextStyle(color: Colors.white70),
                  ),
                ),
              ]),
            ),
            if (widget.trailing != null) widget.trailing!,
          ]),
        ),
      ]),
    );
  }
}

/// Batería de los audífonos: icono que se llena según el nivel y porcentaje.
class BatteryPill extends StatelessWidget {
  const BatteryPill({super.key, required this.level});
  final int level;

  static IconData iconFor(int l) {
    if (l >= 95) return Icons.battery_full_rounded;
    const bars = [
      Icons.battery_0_bar_rounded,
      Icons.battery_1_bar_rounded,
      Icons.battery_2_bar_rounded,
      Icons.battery_3_bar_rounded,
      Icons.battery_4_bar_rounded,
      Icons.battery_5_bar_rounded,
      Icons.battery_6_bar_rounded,
    ];
    return bars[(l / 100 * 6).round().clamp(0, 6)];
  }

  @override
  Widget build(BuildContext context) {
    final low = level <= 15;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 5, 12, 5),
      decoration: BoxDecoration(
        color: low
            ? const Color(0xFFEF4444).withValues(alpha: 0.85)
            : Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        RotatedBox(quarterTurns: 1, child: Icon(iconFor(level), size: 18, color: Colors.white)),
        const SizedBox(width: 4),
        TweenAnimationBuilder<double>(
          tween: Tween(end: level.toDouble()),
          duration: const Duration(milliseconds: 600),
          builder: (_, v, __) => Text('${v.round()} %',
              style:
                  const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
        ),
      ]),
    );
  }
}

class _WavesPainter extends CustomPainter {
  _WavesPainter({required this.t, required this.mode, required this.connecting, this.wind = false});
  final double t;
  final bool wind;
  final AncMode? mode;
  final bool connecting;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * 0.34);
    final maxR = size.width * 0.62;
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..color = Colors.white;

    // Brillos de fondo.
    canvas.drawCircle(Offset(size.width * 0.9, 0), size.width * 0.45,
        Paint()..color = Colors.white.withValues(alpha: 0.06));
    canvas.drawCircle(Offset(0, size.height), size.width * 0.35,
        Paint()..color = Colors.white.withValues(alpha: 0.05));

    if (connecting) {
      p
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.8);
      canvas.drawArc(Rect.fromCircle(center: c, radius: 84), t * 2 * math.pi, 1.6, false, p);
      return;
    }

    switch (mode) {
      case null:
      case AncMode.off:
        // Respiración suave.
        final k = (math.sin(t * 2 * math.pi) + 1) / 2;
        p
          ..strokeWidth = 1.5
          ..color = Colors.white.withValues(alpha: 0.12 + 0.1 * k);
        canvas.drawCircle(c, 92 + 6 * k, p);
        canvas.drawCircle(c, 116 + 8 * k, p..color = p.color.withValues(alpha: 0.08 + 0.05 * k));
      case AncMode.anc:
        // Escudo: el "ruido" (puntos) viaja hacia los audífonos y se
        // deshace contra un anillo luminoso que late.
        final pulse = (math.sin(t * 4 * math.pi) + 1) / 2;
        canvas.drawCircle(
            c,
            96,
            Paint()
              ..shader = RadialGradient(colors: [
                Colors.white.withValues(alpha: 0.0),
                Colors.white.withValues(alpha: 0.10 + 0.08 * pulse),
              ], stops: const [
                0.75,
                1
              ]).createShader(Rect.fromCircle(center: c, radius: 96)));
        p
          ..strokeWidth = 2.5 + 1.5 * pulse
          ..color = Colors.white.withValues(alpha: 0.55 + 0.25 * pulse);
        canvas.drawCircle(c, 96, p);
        for (var i = 0; i < 3; i++) {
          final f = 1 - ((t + i / 3) % 1);
          p
            ..strokeWidth = 1.5
            ..color = Colors.white.withValues(alpha: 0.25 * (1 - f));
          canvas.drawCircle(c, 96 + (maxR - 96) * f, p);
        }
        final dot = Paint();
        for (var i = 0; i < 26; i++) {
          final ang = i * 2.39996 + math.sin(i * 1.7) * 0.2;
          final f = (t * 1.5 + i / 26) % 1;
          final r = maxR - (maxR - 100) * f;
          final o = c + Offset(math.cos(ang), math.sin(ang)) * r;
          dot.color = Colors.white.withValues(alpha: 0.55 * math.sin(f * math.pi));
          canvas.drawCircle(o, 1.8 + (i % 3) * 0.6, dot);
        }
        // Antiviento encendido: corrientes de aire sobre el escudo.
        if (wind) _paintWind(canvas, size, c, Paint()..style = PaintingStyle.stroke);
      case AncMode.transparency:
        // El sonido de fuera entra: arcos a ambos lados que avanzan hacia
        // los audífonos, sobre ondas suaves que se abren.
        for (var i = 0; i < 3; i++) {
          final f = (t + i / 3) % 1;
          p
            ..strokeWidth = 1.5
            ..color = Colors.white.withValues(alpha: 0.22 * (1 - f));
          canvas.drawCircle(c, 90 + (maxR - 90) * f, p);
        }
        p.strokeCap = StrokeCap.round;
        for (final side in [0.0, math.pi]) {
          for (var k = 0; k < 4; k++) {
            final f = (t * 2 + k / 4) % 1;
            final r = 165 - 70 * f;
            p
              ..strokeWidth = 4
              ..color = Colors.white.withValues(alpha: 0.7 * math.sin(f * math.pi));
            canvas.drawArc(Rect.fromCircle(center: c, radius: r), side - 0.45, 0.9, false, p);
          }
        }
      case AncMode.adaptive:
        // Arcos que giran a distinto ritmo, como un radar que se ajusta.
        p.strokeCap = StrokeCap.round;
        for (var i = 0; i < 3; i++) {
          final r = 92.0 + i * 24;
          final dir = i.isEven ? 1 : -1;
          final start = dir * t * 2 * math.pi * (1 + i * 0.5);
          final k = (math.sin((t + i / 3) * 2 * math.pi) + 1) / 2;
          p
            ..strokeWidth = 3.5 - i
            ..color = Colors.white.withValues(alpha: 0.35 + 0.35 * k);
          for (var j = 0; j < 3; j++) {
            canvas.drawArc(Rect.fromCircle(center: c, radius: r), start + j * 2 * math.pi / 3,
                0.9 + 0.5 * k, false, p);
          }
        }
    }
  }

  void _paintWind(Canvas canvas, Size size, Offset c, Paint p) {
    // Corrientes de aire que se calman al llegar a los audífonos.
    p
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (var row = 0; row < 6; row++) {
      final y = size.height * (0.06 + row * 0.12);
      final path = Path();
      for (double x = 0; x <= size.width; x += 6) {
        final near = (1 - ((x - c.dx).abs() / (size.width / 2))).clamp(0.0, 1.0);
        final damp = 1 - near * 0.9;
        final yy = y + math.sin(x / 26 + t * 4 * math.pi + row) * 10 * damp;
        x == 0 ? path.moveTo(x, yy) : path.lineTo(x, yy);
      }
      canvas.drawPath(path, p..color = Colors.white.withValues(alpha: 0.2));
    }
    // Ráfagas que cruzan.
    for (var i = 0; i < 5; i++) {
      final f = (t * 1.3 + i / 5) % 1;
      final x = -60 + (size.width + 120) * f;
      final y = size.height * (0.12 + 0.13 * i);
      p
        ..strokeWidth = 3
        ..color = Colors.white.withValues(alpha: 0.5 * math.sin(f * math.pi));
      canvas.drawLine(Offset(x, y), Offset(x + 40, y), p);
    }
  }

  @override
  bool shouldRepaint(_WavesPainter old) =>
      old.t != t || old.mode != mode || old.wind != wind || old.connecting != connecting;
}
