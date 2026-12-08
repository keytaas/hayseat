import 'package:flutter/material.dart';

import '../domain/models.dart';
import '../state/headphone_controller.dart';
import 'eq_page.dart';
import 'theme.dart';
import 'widgets/eq_curve.dart';
import 'widgets/hero_header.dart';
import 'widgets/pill_selector.dart';

const _ancIcons = {
  AncMode.off: Icons.power_settings_new_rounded,
  AncMode.anc: Icons.noise_aware_rounded,
  AncMode.transparency: Icons.hearing_rounded,
  AncMode.adaptive: Icons.auto_awesome_rounded,
};

const _ancShort = {
  AncMode.off: 'Apagado',
  AncMode.anc: 'ANC',
  AncMode.transparency: 'Ambiente',
  AncMode.adaptive: 'Adaptativo',
};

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
        final text = Theme.of(context).textTheme;
        return Scaffold(
          body: SafeArea(
            bottom: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
              children: [
                _Appear(
                  index: 0,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 14, left: 4),
                    child: Text('HaySeat',
                        style: text.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
                  ),
                ),
                _Appear(
                  index: 1,
                  child: HeroHeader(
                    link: c.link,
                    mode: c.ancMode,
                    wind: c.windNoise,
                    trailing: _HeroAction(controller: c),
                  ),
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                  child: Column(children: [
                    if (c.error != null) _ErrorCard(message: c.error!, onClose: c.clearError),
                    if (!connected && (c.scanning || c.devices.isNotEmpty))
                      _DeviceList(controller: c),
                  ]),
                ),
                const SizedBox(height: 28),
                _Appear(
                  index: 2,
                  child: _Section(
                    title: 'Cancelación de ruido',
                    icon: Icons.graphic_eq_rounded,
                    child: Column(children: [
                      PillSelector<AncMode>(
                        options: [
                          for (final m in AncMode.values) PillOption(m, _ancShort[m]!, _ancIcons[m]),
                        ],
                        selected: c.ancMode,
                        onChanged: connected ? c.setAncMode : null,
                      ),
                      AnimatedSize(
                        duration: const Duration(milliseconds: 350),
                        curve: Curves.easeOutCubic,
                        child: c.ancMode == AncMode.anc
                            ? Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(left: 6, bottom: 8),
                                      child: Text('Intensidad', style: text.labelLarge),
                                    ),
                                    PillSelector<AncLevel>(
                                      height: 48,
                                      options: [
                                        for (final l in AncLevel.values.reversed)
                                          PillOption(l, l.label),
                                      ],
                                      selected: c.ancLevel,
                                      onChanged: connected ? c.setAncLevel : null,
                                    ),
                                    const SizedBox(height: 12),
                                    _WindToggle(
                                      value: c.windNoise,
                                      onChanged: connected ? c.setWindNoise : null,
                                    ),
                                  ],
                                ),
                              )
                            : const SizedBox(width: double.infinity),
                      ),
                    ]),
                  ),
                ),
                const SizedBox(height: 28),
                _Appear(
                  index: 3,
                  child: _Section(
                    title: 'Ecualizador',
                    icon: Icons.equalizer_rounded,
                    child: _PresetStrip(controller: c, enabled: connected),
                  ),
                ),
                const SizedBox(height: 28),
                _Appear(
                  index: 4,
                  child: _Section(
                    title: 'Ajustes',
                    icon: Icons.tune_rounded,
                    child: Card(
                      child: Column(children: [
                        SwitchListTile(
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                          secondary: const Icon(Icons.autorenew_rounded),
                          title: const Text('Reaplicar al reconectar'),
                          subtitle: const Text(
                              'Vuelve a enviar ANC y EQ cada vez que se conectan los audífonos'),
                          value: c.autoReapply,
                          onChanged: c.setAutoReapply,
                        ),
                        const Divider(height: 1, indent: 16, endIndent: 16),
                        SwitchListTile(
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                          secondary: const Icon(Icons.music_note_rounded),
                          title: const Text('Mantener EQ en segundo plano'),
                          subtitle: const Text(
                              'Reproduce silencio para que la app siga activa y reenvía el EQ al volver a sonar la música. Gasta algo más de batería.'),
                          value: c.keepEqAlive,
                          onChanged: c.setKeepEqAlive,
                        ),
                      ]),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Interruptor de antiviento: va encima del ANC, no es un modo aparte.
class _WindToggle extends StatelessWidget {
  const _WindToggle({required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      decoration: BoxDecoration(
        color: value ? cs.primaryContainer : cs.surfaceContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: SwitchListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        secondary: AnimatedRotation(
          turns: value ? 1 : 0,
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeOutBack,
          child: Icon(Icons.air_rounded, color: value ? cs.primary : cs.onSurfaceVariant),
        ),
        title: const Text('Antiviento', style: TextStyle(fontWeight: FontWeight.w600)),
        subtitle: const Text('Reduce el ruido del viento con el ANC activo'),
        value: value,
        onChanged: onChanged,
      ),
    );
  }
}

/// Botón de la portada: buscar, cargando o desconectar.
class _HeroAction extends StatelessWidget {
  const _HeroAction({required this.controller});
  final HeadphoneController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final Widget child;
    if (c.link == LinkState.connected) {
      child = IconButton.filledTonal(
        key: const ValueKey('off'),
        tooltip: 'Desconectar',
        style: IconButton.styleFrom(
            backgroundColor: Colors.white.withValues(alpha: 0.2), foregroundColor: Colors.white),
        icon: const Icon(Icons.link_off_rounded),
        onPressed: c.disconnect,
      );
    } else if (c.link == LinkState.connecting || c.scanning) {
      child = const SizedBox(
        key: ValueKey('busy'),
        width: 28,
        height: 28,
        child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
      );
    } else {
      child = FilledButton.icon(
        key: const ValueKey('scan'),
        style: FilledButton.styleFrom(
            backgroundColor: Colors.white, foregroundColor: const Color(0xFF1D4ED8)),
        icon: const Icon(Icons.bluetooth_searching_rounded),
        label: const Text('Buscar'),
        onPressed: c.scan,
      );
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      transitionBuilder: (w, a) => ScaleTransition(scale: a, child: w),
      child: child,
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.icon, required this.child});
  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 12),
        child: Row(children: [
          Icon(icon, size: 20, color: cs.primary),
          const SizedBox(width: 8),
          Text(title,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700)),
        ]),
      ),
      child,
    ]);
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onClose});
  final String message;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Card(
        color: cs.errorContainer,
        child: ListTile(
          leading: Icon(Icons.error_outline_rounded, color: cs.onErrorContainer),
          title: Text(message, style: TextStyle(color: cs.onErrorContainer)),
          trailing: IconButton(
              icon: Icon(Icons.close_rounded, color: cs.onErrorContainer), onPressed: onClose),
        ),
      ),
    );
  }
}

class _DeviceList extends StatelessWidget {
  const _DeviceList({required this.controller});
  final HeadphoneController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Card(
        child: Column(children: [
          if (c.scanning)
            const ListTile(
              leading: Icon(Icons.radar_rounded),
              title: Text('Buscando audífonos…'),
              subtitle: Text('Empareje antes el S40 en Ajustes → Bluetooth'),
            ),
          for (final d in c.devices)
            ListTile(
              leading: CircleAvatar(
                backgroundColor: cs.primaryContainer,
                child: Icon(Icons.headphones_rounded, color: cs.onPrimaryContainer),
              ),
              title: Text(d.name, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(d.id, maxLines: 1, overflow: TextOverflow.ellipsis),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => c.connect(d),
            ),
        ]),
      ),
    );
  }
}

/// Tarjetas de presets con su curva dibujada.
class _PresetStrip extends StatelessWidget {
  const _PresetStrip({required this.controller, required this.enabled});
  final HeadphoneController controller;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final unsavedCustom = c.eqPreset == EqPreset.custom && c.activeCustomId == null;
    final cards = <Widget>[
      _PresetCard(
        label: 'Personalizar',
        icon: Icons.add_rounded,
        gains: unsavedCustom ? [for (final b in c.bands) b.gain] : null,
        selected: unsavedCustom,
        onTap: enabled
            ? () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => EqPage(controller: c)))
            : null,
      ),
      for (final cp in c.customPresets)
        _PresetCard(
          label: cp.name,
          icon: Icons.star_rounded,
          gains: cp.gains,
          selected: c.eqPreset == EqPreset.custom && c.activeCustomId == cp.id,
          onTap: enabled ? () => c.selectCustomPreset(cp.id) : null,
          onLongPress: () => _confirmDelete(context, c, cp),
        ),
      for (final p in EqPreset.values.where((p) => p != EqPreset.custom))
        _PresetCard(
          label: p.label,
          gains: kPresetShapes[p]!,
          selected: c.eqPreset == p,
          onTap: enabled ? () => c.setEqPreset(p) : null,
        ),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(
        height: 116,
        child: ListView.separated(
          clipBehavior: Clip.none,
          scrollDirection: Axis.horizontal,
          itemCount: cards.length,
          separatorBuilder: (_, __) => const SizedBox(width: 10),
          itemBuilder: (_, i) => cards[i],
        ),
      ),
      if (c.customPresets.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 10, left: 6),
          child: Text('Mantenga pulsado un preset ★ para borrarlo',
              style: Theme.of(context).textTheme.bodySmall),
        ),
    ]);
  }
}

class _PresetCard extends StatelessWidget {
  const _PresetCard({
    required this.label,
    required this.selected,
    this.gains,
    this.icon,
    this.onTap,
    this.onLongPress,
  });

  final String label;
  final List<double>? gains;
  final IconData? icon;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final fg = selected ? Colors.white : cs.onSurface;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 250),
      opacity: onTap == null ? 0.5 : 1,
      child: AnimatedScale(
        scale: selected ? 1.0 : 0.95,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutBack,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          width: 120,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            color: selected ? null : cs.surfaceContainerLow,
            gradient: selected
                ? AppTheme.selectedGradient(Theme.of(context).brightness)
                : null,
            border: Border.all(color: selected ? Colors.transparent : cs.outlineVariant),
            boxShadow: selected
                ? [
                    BoxShadow(
                        color: AppTheme.seed.withValues(alpha: 0.35),
                        blurRadius: 14,
                        offset: const Offset(0, 6))
                  ]
                : const [],
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: onTap,
              onLongPress: onLongPress,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: gains != null
                        ? EqCurvePreview(
                            gains: gains!,
                            color: selected ? Colors.white : null,
                            accent: selected ? Colors.white70 : null,
                          )
                        : Center(child: Icon(icon, size: 34, color: cs.primary)),
                  ),
                  const SizedBox(height: 8),
                  Row(children: [
                    if (icon != null && gains != null) ...[
                      Icon(icon, size: 14, color: selected ? Colors.white : cs.primary),
                      const SizedBox(width: 4),
                    ],
                    Expanded(
                      child: Text(label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: fg, fontWeight: FontWeight.w700)),
                    ),
                  ]),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Entrada escalonada de cada sección al abrir la app.
class _Appear extends StatelessWidget {
  const _Appear({required this.index, required this.child});
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 450 + index * 90),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (_, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 24 * (1 - v)), child: child),
      ),
    );
  }
}

Future<void> _confirmDelete(BuildContext context, HeadphoneController c, CustomPreset p) async {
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
