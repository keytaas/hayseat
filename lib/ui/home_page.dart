import 'package:flutter/material.dart';

import '../domain/models.dart';
import '../state/headphone_controller.dart';
import 'diag_page.dart';
import 'eq_page.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key, required this.controller});
  final HeadphoneController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final c = controller;
        final connected = c.link == LinkState.connected;
        final simulated = c.simulated;
        return Scaffold(
          appBar: AppBar(
            title: const Text('HaySeat'),
            actions: [
              IconButton(
                tooltip: 'Pruebas ANC',
                icon: const Icon(Icons.science_outlined),
                onPressed: connected
                    ? () => Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => DiagPage(controller: c)))
                    : null,
              ),
              Row(children: [
                const Text('Simulado'),
                Switch(
                  value: simulated,
                  onChanged: c.setSimulated,
                ),
              ]),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (c.error != null)
                MaterialBanner(
                  content: Text(c.error!),
                  actions: [TextButton(onPressed: c.clearError, child: const Text('OK'))],
                ),
              _ConnectionCard(controller: c),
              const SizedBox(height: 24),
              Text('Cancelación de ruido', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final m in AncMode.values)
                    ChoiceChip(
                      label: Text(m.label),
                      selected: c.ancMode == m,
                      onSelected: connected ? (_) => c.setAncMode(m) : null,
                    ),
                ],
              ),
              if (c.ancMode == AncMode.anc) ...[
                const SizedBox(height: 16),
                SegmentedButton<AncLevel>(
                  segments: [
                    for (final l in AncLevel.values) ButtonSegment(value: l, label: Text(l.label)),
                  ],
                  selected: {c.ancLevel},
                  onSelectionChanged: connected ? (s) => c.setAncLevel(s.first) : null,
                ),
              ],
              const SizedBox(height: 24),
              Text('Ecualizador', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final p in EqPreset.values.where((p) => p != EqPreset.custom))
                    ChoiceChip(
                      label: Text(p.label),
                      selected: c.eqPreset == p,
                      onSelected: connected ? (_) => c.setEqPreset(p) : null,
                    ),
                  for (final cp in c.customPresets)
                    InputChip(
                      avatar: const Icon(Icons.star, size: 18),
                      label: Text(cp.name),
                      selected: c.eqPreset == EqPreset.custom && c.activeCustomId == cp.id,
                      onSelected: connected ? (_) => c.selectCustomPreset(cp.id) : null,
                      onDeleted: () => _confirmDelete(context, c, cp),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              const SizedBox(height: 16),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Reaplicar al reconectar'),
                subtitle: const Text('Vuelve a enviar ANC y EQ cada vez que se conectan los audífonos'),
                value: c.autoReapply,
                onChanged: c.setAutoReapply,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Mantener EQ en segundo plano'),
                subtitle: const Text(
                    'Reproduce silencio para que la app siga activa y reenvía el EQ al volver a sonar la música. Gasta algo más de batería.'),
                value: c.keepEqAlive,
                onChanged: c.setKeepEqAlive,
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.tune),
                label: Text(c.eqPreset == EqPreset.custom && c.activeCustomId == null
                    ? 'Personalizado (activo)'
                    : 'Ecualizador personalizado'),
                onPressed: connected
                    ? () => Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => EqPage(controller: c)))
                    : null,
              ),
            ],
          ),
        );
      },
    );
  }
}

Future<void> _confirmDelete(
    BuildContext context, HeadphoneController c, CustomPreset p) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('¿Borrar «${p.name}»?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Borrar')),
      ],
    ),
  );
  if (ok == true) await c.deleteCustomPreset(p.id);
}

class _ConnectionCard extends StatelessWidget {
  const _ConnectionCard({required this.controller});
  final HeadphoneController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    switch (c.link) {
      case LinkState.connected:
        return Card(
          child: ListTile(
            leading: const Icon(Icons.headphones),
            title: const Text('Conectado'),
            trailing: TextButton(onPressed: c.disconnect, child: const Text('Desconectar')),
          ),
        );
      case LinkState.connecting:
        return const Card(
          child: ListTile(leading: CircularProgressIndicator(), title: Text('Conectando...')),
        );
      case LinkState.disconnected:
        return Card(
          child: Column(children: [
            ListTile(
              leading: const Icon(Icons.bluetooth_searching),
              title: const Text('Sin conectar'),
              trailing: c.scanning
                  ? const SizedBox(
                      width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
                  : FilledButton(onPressed: c.scan, child: const Text('Buscar')),
            ),
            for (final d in c.devices)
              ListTile(
                title: Text(d.name),
                subtitle: Text(d.id),
                onTap: () => c.connect(d),
              ),
          ]),
        );
    }
  }
}
