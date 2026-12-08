import 'package:flutter/material.dart';

import '../theme.dart';

class PillOption<T> {
  const PillOption(this.value, this.label, [this.icon]);
  final T value;
  final String label;
  final IconData? icon;
}

/// Selector tipo píldora con un indicador que se desliza hasta la opción
/// elegida (ANC, nivel de ANC…).
class PillSelector<T> extends StatelessWidget {
  const PillSelector({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.height = 76,
  });

  final List<PillOption<T>> options;
  final T selected;
  final ValueChanged<T>? onChanged;
  final double height;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final index = options.indexWhere((o) => o.value == selected).clamp(0, options.length - 1);
    final enabled = onChanged != null;
    final hasIcons = options.any((o) => o.icon != null);
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 250),
      opacity: enabled ? 1 : 0.5,
      child: Container(
        height: height,
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: cs.surfaceContainer,
          borderRadius: BorderRadius.circular(height / 2.6),
        ),
        child: LayoutBuilder(builder: (context, box) {
          final w = box.maxWidth / options.length;
          return Stack(children: [
            AnimatedPositioned(
              duration: const Duration(milliseconds: 380),
              curve: Curves.easeOutBack,
              left: w * index,
              top: 0,
              bottom: 0,
              width: w,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: AppTheme.selectedGradient(Theme.of(context).brightness),
                  borderRadius: BorderRadius.circular((height - 10) / 2.6),
                  boxShadow: [
                    BoxShadow(
                        color: AppTheme.seed.withValues(alpha: 0.35),
                        blurRadius: 12,
                        offset: const Offset(0, 4)),
                  ],
                ),
              ),
            ),
            Row(children: [
              for (var i = 0; i < options.length; i++)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: i == index,
                    label: options[i].label,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: enabled ? () => onChanged!(options[i].value) : null,
                      child: _PillItem(option: options[i], active: i == index, showIcon: hasIcons),
                    ),
                  ),
                ),
            ]),
          ]);
        }),
      ),
    );
  }
}

class _PillItem<T> extends StatelessWidget {
  const _PillItem({required this.option, required this.active, required this.showIcon});
  final PillOption<T> option;
  final bool active;
  final bool showIcon;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = active ? Colors.white : cs.onSurfaceVariant;
    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: color),
      duration: const Duration(milliseconds: 250),
      builder: (context, c, _) => Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (showIcon && option.icon != null)
            AnimatedScale(
              scale: active ? 1.15 : 1,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutBack,
              child: Icon(option.icon, color: c, size: 24),
            ),
          if (showIcon) const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                option.label,
                maxLines: 1,
                style: TextStyle(
                  color: c,
                  fontSize: showIcon ? 11 : 14,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
