import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/models.dart';
import '../theme.dart';

/// Portada animada: los audífonos en el centro y ondas que muestran el modo
/// (hacia dentro = ANC, hacia fuera = transparencia, etc.).
class HeroHeader extends StatefulWidget {
  const HeroHeader({super.key, required this.link, required this.mode, this.trailing});
  final LinkState link;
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
        AncMode.anc => 'Cancelación activa',
        AncMode.transparency => 'Escuchando el entorno',
        AncMode.windNoise => 'Reducción de viento',
        AncMode.adaptive => 'Se ajusta a tu entorno',
      };

  @override
  Widget build(BuildContext context) {
    final b = Theme.of(context).brightness;
    final connected = widget.link == LinkState.connected;
    return Container(
      height: 300,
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
            child: AnimatedBuilder(
              animation: _t,
              builder: (_, __) => CustomPaint(
                painter: _WavesPainter(
                  t: _t.value,
                  mode: connected ? widget.mode : null,
                  connecting: widget.link == LinkState.connecting,
                ),
              ),
            ),
          ),
        ),
        Align(
          alignment: const Alignment(0, -0.15),
          child: AnimatedScale(
            scale: connected ? 1 : 0.88,
            duration: const Duration(milliseconds: 500),
            curve: Curves.easeOutBack,
            child: Container(
              width: 112,
              height: 112,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.18),
                border: Border.all(color: Colors.white.withValues(alpha: 0.5), width: 1.5),
              ),
              child: AnimatedOpacity(
                opacity: connected ? 1 : 0.6,
                duration: const Duration(milliseconds: 400),
                child: const Icon(Icons.headphones_rounded, size: 60, color: Colors.white),
              ),
            ),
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
                    style: TextStyle(
                        color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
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

class _WavesPainter extends CustomPainter {
  _WavesPainter({required this.t, required this.mode, required this.connecting});
  final double t;
  final AncMode? mode;
  final bool connecting;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * 0.425);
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
      canvas.drawArc(Rect.fromCircle(center: c, radius: 74), t * 2 * math.pi, 1.6, false, p);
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
        canvas.drawCircle(c, 74 + 6 * k, p);
        canvas.drawCircle(c, 96 + 8 * k, p..color = p.color.withValues(alpha: 0.08 + 0.05 * k));
      case AncMode.anc:
        // Anillos que se cierran sobre los audífonos: el ruido queda fuera.
        for (var i = 0; i < 4; i++) {
          final f = 1 - ((t + i / 4) % 1);
          final r = 64 + (maxR - 64) * f;
          p
            ..strokeWidth = 2 + 2 * (1 - f)
            ..color = Colors.white.withValues(alpha: 0.45 * (1 - f));
          canvas.drawCircle(c, r, p);
        }
        p
          ..strokeWidth = 3
          ..color = Colors.white.withValues(alpha: 0.7);
        canvas.drawCircle(c, 64, p);
      case AncMode.transparency:
        // Ondas que salen: el sonido de fuera entra libre.
        for (var i = 0; i < 4; i++) {
          final f = (t + i / 4) % 1;
          final r = 60 + (maxR - 60) * f;
          p
            ..strokeWidth = 2
            ..color = Colors.white.withValues(alpha: 0.5 * (1 - f));
          canvas.drawCircle(c, r, p);
        }
      case AncMode.windNoise:
        // Corrientes de aire que se suavizan.
        p
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round;
        for (var row = 0; row < 5; row++) {
          final y = size.height * (0.12 + row * 0.15);
          final path = Path();
          for (double x = 0; x <= size.width; x += 6) {
            final damp = (1 - (1 - ((x - c.dx).abs() / (size.width / 2))).clamp(0.0, 1.0) * 0.85);
            final yy = y +
                math.sin(x / 28 + t * 2 * math.pi + row) * 8 * damp;
            x == 0 ? path.moveTo(x, yy) : path.lineTo(x, yy);
          }
          canvas.drawPath(path, p..color = Colors.white.withValues(alpha: 0.18));
        }
      case AncMode.adaptive:
        // Anillos que respiran con distinto ritmo.
        for (var i = 0; i < 3; i++) {
          final k = (math.sin((t + i / 3) * 2 * math.pi) + 1) / 2;
          p
            ..strokeWidth = 2
            ..color = Colors.white.withValues(alpha: 0.15 + 0.3 * k);
          canvas.drawCircle(c, 72 + i * 26 + 10 * k, p);
        }
    }
  }

  @override
  bool shouldRepaint(_WavesPainter old) =>
      old.t != t || old.mode != mode || old.connecting != connecting;
}
