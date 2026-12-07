// business_library_dialog_helpers.dart
//
// QUÉ HACE:
// Centraliza el diálogo modal de entrada de texto con ciclo de vida seguro,
// la traducción de errores y los SnackBar compartidos por las acciones CRUD de la Biblioteca.
//
// CÓMO FUNCIONA:
// - `_BusinessLibraryTextPromptDialog` (StatefulWidget) posee el `TextEditingController`
//   dentro de la propia ruta modal y solo lo libera en `State.dispose()` cuando la
//   animación de salida y el cierre del teclado ya desmontaron el `TextField`.
// - Usa tokens `ColorScheme` del tema activo (claro/oscuro) sin colores fijos.
// - Expone únicamente mensajes validados (`ArgumentError`) y oculta excepciones o rutas crudas.
//
// POR QUÉ:
// Evita `A TextEditingController was used after being disposed` (`No se pudo mostrar este
// componente.`) al cerrar modales de crear/renombrar y elimina duplicación (< 170 líneas).

import 'package:flutter/material.dart';
import '../../../../core/theme/nano_transitions.dart';
import '../widgets/nano_glass_dialog.dart';
import '../widgets/nano_metallic_button.dart';

/// Muestra un modal `NanoGlassDialog` con campo de texto cuyo `TextEditingController`
/// vive exactamente el mismo ciclo de vida que la ruta modal.
Future<String?> showBusinessLibraryTextDialog({
  required BuildContext context,
  required String title,
  String? subtitle,
  required IconData icon,
  Color? iconColor,
  required String hint,
  String initialValue = '',
  required String confirmLabel,
  required IconData confirmIcon,
}) {
  return showNanoModalDialog<String>(
    context: context,
    builder: (_) => _BusinessLibraryTextPromptDialog(
      title: title,
      subtitle: subtitle,
      icon: icon,
      iconColor: iconColor,
      hint: hint,
      initialValue: initialValue,
      confirmLabel: confirmLabel,
      confirmIcon: confirmIcon,
    ),
  );
}

/// Diálogo con estado propio para impedir que `TextEditingController` se libere
/// antes de terminar la transición de salida del modal y el cierre del teclado.
final class _BusinessLibraryTextPromptDialog extends StatefulWidget {
  const _BusinessLibraryTextPromptDialog({
    required this.title,
    this.subtitle,
    required this.icon,
    this.iconColor,
    required this.hint,
    required this.initialValue,
    required this.confirmLabel,
    required this.confirmIcon,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final Color? iconColor;
  final String hint;
  final String initialValue;
  final String confirmLabel;
  final IconData confirmIcon;

  @override
  State<_BusinessLibraryTextPromptDialog> createState() =>
      _BusinessLibraryTextPromptDialogState();
}

final class _BusinessLibraryTextPromptDialogState
    extends State<_BusinessLibraryTextPromptDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() => Navigator.of(context).pop(_controller.text.trim());

  @override
  Widget build(BuildContext context) {
    return NanoGlassDialog(
      title: widget.title,
      subtitle: widget.subtitle,
      icon: widget.icon,
      iconColor: widget.iconColor,
      onClose: () => Navigator.of(context).pop(),
      content: buildBusinessLibraryDialogField(
        _controller,
        widget.hint,
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        NanoMetallicButton(
          label: 'Cancelar',
          style: NanoMetallicButtonStyle.subtle,
          onPressed: () => Navigator.of(context).pop(),
        ),
        NanoMetallicButton(
          label: widget.confirmLabel,
          icon: widget.confirmIcon,
          style: NanoMetallicButtonStyle.primary,
          onPressed: _submit,
        ),
      ],
    );
  }
}

/// Campo de texto modal consistente con el sistema de diseño adaptativo de Nano.
Widget buildBusinessLibraryDialogField(
  TextEditingController controller,
  String hint, {
  ValueChanged<String>? onSubmitted,
}) => Builder(
  builder: (context) {
    final colors = Theme.of(context).colorScheme;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(
        color: colors.outlineVariant.withValues(alpha: 0.6),
        width: 1,
      ),
    );
    return TextField(
      controller: controller,
      autofocus: true,
      textInputAction: TextInputAction.done,
      onSubmitted: onSubmitted,
      style: TextStyle(fontSize: 14, color: colors.onSurface),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(
          fontSize: 14,
          color: colors.onSurfaceVariant.withValues(alpha: 0.7),
        ),
        filled: true,
        fillColor: colors.surfaceContainerHighest.withValues(alpha: 0.45),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: border,
        enabledBorder: border,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colors.primary, width: 1.4),
        ),
      ),
    );
  },
);

/// Devuelve el texto de validación de `ArgumentError` o un respaldo limpio en español.
String friendlyBusinessLibraryError(Object error, String fallback) {
  if (error is ArgumentError && error.message is String) {
    final msg = (error.message as String).trim();
    if (msg.isNotEmpty) return msg;
  }
  return fallback;
}

/// Muestra un aviso flotante sin exponer detalles técnicos ni rutas del dispositivo.
void showBusinessLibraryError(ScaffoldMessengerState messenger, String message) {
  messenger.showSnackBar(
    SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
  );
}
