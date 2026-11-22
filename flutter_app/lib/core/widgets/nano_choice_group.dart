import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/theme/nano_motion.dart';
import 'package:nanoai/core/theme/nano_type.dart';

/// Opción de un [ChoiceGroup] (value + label + icon).
class ChoiceOption {
  final String value;
  final String label;
  final IconData icon;

  const ChoiceOption(this.value, this.label, this.icon);
}

/// Grupo de elección compacto con contraste WCAG y distribución uniforme.
///
/// Qué hace: Muestra título, descripción animada y botones de selección.
/// Cómo se conecta: Usado por [AutomationDashboardDialogs.pickMode].
/// Por qué: Evita que la última opción caiga sola a otra fila y usa
/// [NanoColors.onPrimaryContainer] sobre [NanoColors.primaryContainer] para
/// garantizar lectura clara en modo oscuro y claro.
class ChoiceGroup extends StatelessWidget {
  const ChoiceGroup({
    super.key,
    required this.label,
    required this.description,
    required this.options,
    required this.selectedValue,
    required this.onSelected,
    required this.colors,
  });

  final String label;
  final String description;
  final List<ChoiceOption> options;
  final String selectedValue;
  final ValueChanged<String> onSelected;
  final NanoColors colors;

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: NanoType.body(colors.onSurface).copyWith(
            fontSize: 16.5,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 6),
        AnimatedSize(
          duration: NanoMotion.adapt(context, NanoMotionDurations.standard),
          curve: NanoMotionCurves.emphasized,
          alignment: Alignment.topLeft,
          child: Text(
            description,
            key: ValueKey(description),
            style: NanoType.caption(colors.onSurfaceVariant).copyWith(
              fontSize: 12.5,
              height: 1.35,
            ),
          ),
        ),
        const SizedBox(height: NanoSpacing.md),
        LayoutBuilder(
          builder: (context, constraints) {
            final useSingleRow =
                options.length <= 3 &&
                constraints.maxWidth >= 260 &&
                textScale <= 1.25;
            if (useSingleRow) {
              return Row(
                children: [
                  for (var i = 0; i < options.length; i++) ...[
                    if (i > 0) const SizedBox(width: NanoSpacing.sm),
                    Expanded(
                      child: _ChoicePill(
                        option: options[i],
                        selected: selectedValue == options[i].value,
                        colors: colors,
                        onTap: () => onSelected(options[i].value),
                      ),
                    ),
                  ],
                ],
              );
            }
            return Wrap(
              spacing: NanoSpacing.sm,
              runSpacing: NanoSpacing.sm,
              children: [
                for (final option in options)
                  _ChoicePill(
                    option: option,
                    selected: selectedValue == option.value,
                    colors: colors,
                    onTap: () => onSelected(option.value),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _ChoicePill extends StatelessWidget {
  const _ChoicePill({
    required this.option,
    required this.selected,
    required this.colors,
    required this.onTap,
  });

  final ChoiceOption option;
  final bool selected;
  final NanoColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? colors.onPrimaryContainer : colors.onSurface;
    final iconColor = selected
        ? colors.onPrimaryContainer
        : colors.onSurfaceVariant;
    final bg = selected
        ? colors.primaryContainer
        : colors.surfaceVariant.withValues(alpha: 0.45);
    final border = selected
        ? colors.outline.withValues(alpha: 0.55)
        : colors.outlineVariant.withValues(alpha: 0.40);

    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: NanoShapes.full,
        side: BorderSide(color: border, width: selected ? 1.2 : 0.9),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: NanoSpacing.sm,
            vertical: 10,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(option.icon, size: 16, color: iconColor),
                const SizedBox(width: 6),
                Text(
                  option.label,
                  maxLines: 1,
                  style: NanoType.caption(fg).copyWith(
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
