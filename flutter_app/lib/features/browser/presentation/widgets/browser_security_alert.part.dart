part of 'browser_security_dialogs.dart';

/// Construye un [AlertDialog] de seguridad alineado al tema activo de Nano.
///
/// QUÉ HACE: Unifica fondo, bordes redondeados, título e icono de advertencia
/// para los diálogos de seguridad del navegador WebView.
/// CÓMO FUNCIONA: Lee [ColorScheme] del contexto activo para heredar cualquiera de
/// los 11 temas universales de Nano.
/// POR QUÉ EXISTE: Elimina duplicación en [BrowserSecurityDialogs] (< 200 líneas).
AlertDialog _buildBrowserSecurityAlert(
  BuildContext context, {
  required IconData icon,
  required Color iconColor,
  required String title,
  required Widget content,
  required List<Widget> actions,
}) {
  final scheme = Theme.of(context).colorScheme;
  return AlertDialog(
    backgroundColor: scheme.surfaceContainerHigh,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(
        color: scheme.outlineVariant.withValues(alpha: 0.45),
        width: 0.8,
      ),
    ),
    title: Row(
      children: [
        Icon(icon, color: iconColor, size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    ),
    content: content,
    actions: actions,
  );
}
