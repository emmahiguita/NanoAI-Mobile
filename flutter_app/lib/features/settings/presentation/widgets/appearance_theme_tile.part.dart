part of 'appearance_settings_card.dart';

/// Fila individual de selección de tema en lista vertical con Chip cromático y Radio botón.
///
/// 1. Qué hace: Presenta una fila interactiva de altura uniforme (`minHeight: 52`) con icono,
///    nombre del tema sin distorsión, chip de muestra cromática y radio botón exclusivo.
/// 2. Para qué sirve: Estandariza la elección de apariencia en una lista vertical escaneable.
/// 3. Cómo funciona: Combina insignia de icono, título expandido, píldora [_buildThemeChip]
///    con muestra concéntrica ([bgSample] + [accentSample]) y [_buildRadio] animado.
/// 4. Entradas y salidas: Recibe [id], [sublabel], [bgSample], [accentSample], [icon],
///    [isSelected], [colors] y dispara [onTap] al pulsar la fila.
/// 5. Dependencias: Material [InkWell], [Semantics] y tokens [NanoColors].
/// 6. Estado modificado: Inmutable; notifica selección mediante [onTap].
/// 7. Errores controlados: Previene distorsión tipográfica eliminando `FittedBox` y aplicando
///    truncado limpio (`TextOverflow.ellipsis`) con altura mínima garantizada.
/// 8. Responsabilidad arquitectónica: Subcomponente de presentación de `AppearanceSettingsCard`.
class _ThemeTile extends StatelessWidget {
  final String id;
  final String sublabel;
  final Color bgSample;
  final Color accentSample;
  final IconData icon;
  final bool isSelected;
  final NanoColors colors;
  final VoidCallback onTap;

  const _ThemeTile({
    required this.id,
    required this.sublabel,
    required this.bgSample,
    required this.accentSample,
    required this.icon,
    required this.isSelected,
    required this.colors,
    required this.onTap,
  });

  /// Construye la fila accesible del tema con realce sutil cuando está seleccionada.
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final rowBg = isSelected
        ? colors.primary.withValues(alpha: isDark ? 0.10 : 0.06)
        : Colors.transparent;

    return Semantics(
      button: true,
      selected: isSelected,
      label: 'Tema $id, $sublabel',
      child: Material(
        color: rowBg,
        child: InkWell(
          onTap: onTap,
          splashColor: colors.primary.withValues(alpha: 0.08),
          highlightColor: colors.primary.withValues(alpha: 0.04),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? colors.primary.withValues(alpha: 0.15)
                          : colors.surfaceVariant.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      icon,
                      size: 15,
                      color: isSelected ? colors.primary : colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      id,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: isSelected ? colors.primary : colors.onSurface,
                        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                        fontSize: 13,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _buildThemeChip(isDark),
                  const SizedBox(width: 10),
                  _buildRadio(isDark),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Construye el chip compacto que agrupa la muestra cromática dual y el descriptor [sublabel].
  Widget _buildThemeChip(bool isDark) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: isSelected
          ? colors.primary.withValues(alpha: isDark ? 0.16 : 0.10)
          : colors.surfaceVariant.withValues(alpha: isDark ? 0.40 : 0.55),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(
        color: isSelected
            ? colors.primary.withValues(alpha: 0.45)
            : colors.outlineVariant.withValues(alpha: isDark ? 0.25 : 0.35),
        width: 0.8,
      ),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: bgSample,
            shape: BoxShape.circle,
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.28)
                  : Colors.black.withValues(alpha: 0.18),
              width: 0.8,
            ),
          ),
          child: Center(
            child: Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: accentSample,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          sublabel,
          maxLines: 1,
          style: TextStyle(
            fontFamily: 'Inter',
            color: isSelected ? colors.primary : colors.onSurfaceVariant,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            fontSize: 11,
            decoration: TextDecoration.none,
          ),
        ),
      ],
    ),
  );

  /// Renderiza el indicador circular de selección exclusiva (Radio botón estilo iOS/M3).
  Widget _buildRadio(bool isDark) => AnimatedContainer(
    duration: const Duration(milliseconds: 160),
    curve: Curves.easeOutCubic,
    width: 18,
    height: 18,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(
        color: isSelected
            ? colors.primary
            : colors.outlineVariant.withValues(alpha: isDark ? 0.40 : 0.55),
        width: isSelected ? 1.8 : 1.2,
      ),
      color: isSelected
          ? colors.primary.withValues(alpha: 0.14)
          : Colors.transparent,
    ),
    child: isSelected
        ? Center(
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.primary,
              ),
            ),
          )
        : null,
  );
}
