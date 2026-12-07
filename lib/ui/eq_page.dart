import 'package:flutter/material.dart';

import '../state/headphone_controller.dart';

class EqPage extends StatelessWidget {
  const EqPage({super.key, required this.controller});
  final HeadphoneController controller;

  static String _freq(int hz) => hz >= 1000 ? '${hz ~/ 1000}k' : '$hz';

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final c = controller;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Ecualizador personalizado'),
            actions: [
              IconButton(
                  tooltip: 'Restablecer',
                  icon: const Icon(Icons.restart_alt),
                  onPressed: c.resetBands),
            ],
          ),
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (var i = 0; i < c.bands.length; i++)
                      Column(children: [
                        Text('${c.bands[i].gain >= 0 ? '+' : ''}${c.bands[i].gain.toStringAsFixed(0)} dB'),
                        Expanded(
                          child: RotatedBox(
                            quarterTurns: 3,
                            child: Slider(
                              min: -6,
                              max: 6,
                              divisions: 12,
                              value: c.bands[i].gain,
                              onChanged: (v) => c.setBandGain(i, v),
                            ),
                          ),
                        ),
                        Text(_freq(c.bands[i].frequency)),
                      ]),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.star_border),
                    label: const Text('Guardar preset'),
                    onPressed: () => _savePreset(context, c),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    icon: const Icon(Icons.check),
                    label: const Text('Aplicar'),
                    onPressed: c.applyCustomEq,
                  ),
                ),
              ]),
            ]),
          ),
        );
      },
    );
  }
}

Future<void> _savePreset(BuildContext context, HeadphoneController c) async {
  final text = TextEditingController();
  final name = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Guardar como preset'),
      content: TextField(
        controller: text,
        autofocus: true,
        maxLength: 20,
        decoration: const InputDecoration(hintText: 'Nombre, p. ej. «Gym»'),
        onSubmitted: (v) => Navigator.pop(ctx, v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(ctx, text.text), child: const Text('Guardar')),
      ],
    ),
  );
  if (name != null) {
    await c.saveCustomPreset(name);
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Preset «${name.trim().isEmpty ? 'Mi EQ' : name.trim()}» guardado')));
    }
  }
}
