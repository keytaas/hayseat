import 'package:flutter/material.dart';

import '../state/headphone_controller.dart';
import 'widgets/eq_curve.dart';

class EqPage extends StatelessWidget {
  const EqPage({super.key, required this.controller});
  final HeadphoneController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final c = controller;
        final cs = Theme.of(context).colorScheme;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Ecualizador'),
            actions: [
              IconButton(
                  tooltip: 'Restablecer',
                  icon: const Icon(Icons.restart_alt_rounded),
                  onPressed: c.resetBands),
            ],
          ),
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Arrastre cada punto hacia arriba o abajo (−12 a +12 dB).',
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(color: cs.onSurfaceVariant)),
                const SizedBox(height: 16),
                Expanded(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
                      child: EqCurveEditor(bands: c.bands, onChanged: c.setBandGain),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const SizedBox(height: 20),
                Row(children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                      icon: const Icon(Icons.star_outline_rounded),
                      label: const Text('Guardar preset'),
                      onPressed: () => _savePreset(context, c),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                      icon: const Icon(Icons.check_rounded),
                      label: const Text('Aplicar'),
                      onPressed: () async {
                        await c.applyCustomEq();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('EQ personalizado aplicado')));
                        }
                      },
                    ),
                  ),
                ]),
              ]),
            ),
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
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Preset «${name.trim().isEmpty ? 'Mi EQ' : name.trim()}» guardado')));
    }
  }
}
