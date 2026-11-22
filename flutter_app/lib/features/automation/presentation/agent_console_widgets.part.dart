// agent_console_widgets.part.dart — Componentes atómicos y estilos de AgentConsoleSection.
//
// QUÉ HACE:
// Define `_GroupLabel`, `_GestureButton` y los constructores de estilo reutilizables
// (`_inputDecoration`, `_filledStyle`, `_outlinedStyle`) para la consola del agente.
//
// CÓMO FUNCIONA:
// Centraliza bordes `const OutlineInputBorder`, densidades compactas Material 3 Expressive
// y tipografía semántica `NanoType` sin duplicar código entre botones y campos.
//
// POR QUÉ EXISTE:
// Elimina duplicación (DRY) y mantiene cada archivo bajo el límite estricto de 200 líneas.

part of 'agent_console_section.dart';

/// Construye la decoración estándar de campos de texto con borde constante sin alocaciones extra.
InputDecoration _inputDecoration(
  NanoColors colors, {
  required String label,
  String? helper,
}) {
  return InputDecoration(
    labelText: label,
    helperText: helper,
    helperMaxLines: 1,
    labelStyle: NanoType.label(colors.onSurfaceVariant),
    helperStyle: helper != null ? NanoType.caption(colors.onSurfaceVariant) : null,
    border: const OutlineInputBorder(borderRadius: BorderRadius.zero),
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
  );
}

/// Estilo compacto Material 3 para botones primarios de acción en la consola.
ButtonStyle _filledStyle(NanoColors colors) {
  return FilledButton.styleFrom(
    backgroundColor: colors.primaryContainer,
    foregroundColor: colors.onPrimaryContainer,
    disabledBackgroundColor: colors.surfaceVariant,
    disabledForegroundColor: colors.onSurfaceVariant,
    visualDensity: VisualDensity.compact,
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
  );
}

/// Estilo compacto Material 3 para botones secundarios con contorno semántico.
ButtonStyle _outlinedStyle(NanoColors colors) {
  return OutlinedButton.styleFrom(
    foregroundColor: colors.onSurface,
    side: BorderSide(color: colors.outlineVariant),
    visualDensity: VisualDensity.compact,
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
  );
}

/// Etiqueta overline de sub-grupo dentro de la consola Dev para facilitar el escaneo visual.
class _GroupLabel extends StatelessWidget {
  final String text;
  final NanoColors colors;

  const _GroupLabel(this.text, this.colors);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        bottom: NanoSpacing.xs,
        top: NanoSpacing.xs,
      ),
      child: Text(
        text.toUpperCase(),
        style: NanoType.overline(colors.onSurfaceVariant),
      ),
    );
  }
}

/// Botón compacto para ejecutar un gesto global Android (Volver, Ajustes, Deslizar).
class _GestureButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final NanoColors colors;

  const _GestureButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 16),
      label: Text(label, style: NanoType.label(colors.onSurface)),
      style: _outlinedStyle(colors),
    );
  }
}
