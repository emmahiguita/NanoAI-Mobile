part of 'personalization_studio_screen.dart';

/// PERSONALIZATION-STUDIO-SINGLE-INPUT-DIALOG — Diálogo con ciclo de vida seguro.
///
/// **QUÉ HACE:**
/// Presenta un cuadro modal con campo de texto para captura de datos
/// (nombres de contactos, respuestas posibles) devolviendo el texto limpio.
///
/// **CÓMO FUNCIONA:**
/// Encapsula el TextEditingController dentro de su propio State (StatefulWidget)
/// y lo libera en dispose() solo después de que el modal haya salido del árbol.
///
/// **POR QUÉ:**
/// Previene la aserción de Flutter '_dependents.isEmpty: is not true' provocada
/// al disponer controladores mientras el diálogo aún se anima en el Navigator.
class _SingleInputDialog extends StatefulWidget {
  final String title;
  final String labelText;
  final String? hintText;
  final String confirmText;
  final int maxLines;
  final int maxLength;

  const _SingleInputDialog({
    required this.title,
    required this.labelText,
    this.hintText,
    this.confirmText = 'Guardar',
    this.maxLines = 1,
    this.maxLength = 100,
  });

  @override
  State<_SingleInputDialog> createState() => _SingleInputDialogState();
}

class _SingleInputDialogState extends State<_SingleInputDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = NanoThemeExtension.of(context).colors;
    final green = NanoTextColors.forText(const Color(0xFF00E676), colors);
    final borderColor = isDark ? const Color(0x22FFFFFF) : colors.outline;

    return AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: borderColor, width: 0.8),
      ),
      backgroundColor: isDark ? const Color(0xFF162036) : colors.surface,
      title: Text(
        widget.title,
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.bold,
          color: isDark ? Colors.white : colors.onSurface,
        ),
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLines: widget.maxLines,
        maxLength: widget.maxLength,
        style: TextStyle(
          fontSize: 12,
          color: isDark ? Colors.white : colors.onSurface,
        ),
        decoration: InputDecoration(
          labelText: widget.labelText,
          hintText: widget.hintText,
          labelStyle: TextStyle(fontSize: 11, color: green),
          hintStyle: TextStyle(
            fontSize: 10.5,
            color: isDark ? Colors.white38 : colors.onSurfaceVariant,
          ),
          filled: true,
          fillColor: isDark
              ? const Color(0x0CFFFFFF)
              : colors.surfaceVariant.withValues(alpha: 0.85),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.zero,
            borderSide: BorderSide(color: borderColor),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.zero,
            borderSide: BorderSide(color: borderColor),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.zero,
            borderSide: BorderSide(color: borderColor),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar', style: TextStyle(fontSize: 11)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          onPressed: () {
            final val = _controller.text.trim();
            Navigator.of(context).pop(val);
          },
          child: Text(
            widget.confirmText,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}
