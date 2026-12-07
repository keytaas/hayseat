import 'dart:async';

import 'package:flutter/material.dart';

import '../device/s40_codec.dart';
import '../state/headphone_controller.dart';

/// Pruebas del modo ANC: envía tramas sueltas y muestra el registro.
class DiagPage extends StatefulWidget {
  const DiagPage({super.key, required this.controller});
  final HeadphoneController controller;

  @override
  State<DiagPage> createState() => _DiagPageState();
}

class _Test {
  const _Test(this.label, this.bytes);
  final String label;
  final List<int> bytes;
}

List<int> _info(int attr, int value) =>
    S40Codec.frame(S40Codec.cmdSetDeviceInfo, [0x02, attr, value]);

final _tests = <_Test>[
  _Test('1 · Off (sn 00)', _info(0x04, 0x00)),
  _Test('2 · ANC (sn 00)', _info(0x04, 0x01)),
  _Test('3 · Transparencia (sn 00)', _info(0x04, 0x02)),
  _Test('4 · Adaptativo (sn 00)', _info(0x04, 0x04)),
  _Test('5 · Antiviento apagado (attr 0C = 0)', _info(0x0C, 0x00)),
  _Test('6 · Modo juego apagado (attr 05 = 0)', _info(0x05, 0x00)),
  _Test('7 · Pedir nivel ANC (F3 000B)', S40Codec.getConfig(S40Codec.cfgAncLevel)),
];

class _DiagPageState extends State<DiagPage> {
  final _lines = <String>[];
  final _hex = TextEditingController(text: 'AA BB CC C0 08 00 04 00 02 04 02 DD EE FF');
  StreamSubscription<String>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = widget.controller.transport.log.listen((l) => setState(() => _lines.insert(0, l)));
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _send(List<int> bytes) async {
    try {
      await widget.controller.transport.sendRaw(bytes);
    } catch (e) {
      setState(() => _lines.insert(0, '! $e'));
    }
  }

  List<int>? _parseHex(String s) {
    final clean = s.replaceAll(RegExp(r'[^0-9a-fA-F]'), '');
    if (clean.isEmpty || clean.length.isOdd) return null;
    return [for (var i = 0; i < clean.length; i += 2) int.parse(clean.substring(i, i + 2), radix: 16)];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pruebas ANC')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Con los audífonos puestos, pulse cada prueba y escuche si cambia el sonido.'),
          const SizedBox(height: 12),
          for (final t in _tests)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: OutlinedButton(onPressed: () => _send(t.bytes), child: Text(t.label)),
            ),
          const Divider(height: 32),
          TextField(
            controller: _hex,
            decoration: const InputDecoration(labelText: 'Trama en hex (solo canal de control CF05)'),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () {
              final b = _parseHex(_hex.text);
              if (b == null) {
                setState(() => _lines.insert(0, '! hex no válido'));
              } else {
                _send(b);
              }
            },
            child: const Text('Enviar'),
          ),
          const Divider(height: 32),
          Text('Registro', style: Theme.of(context).textTheme.titleMedium),
          for (final l in _lines.take(50))
            SelectableText(l, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
        ],
      ),
    );
  }
}
