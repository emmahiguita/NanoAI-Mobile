// messaging_channel_permission_bar.part.dart
// QUÉ HACE: Barra de estado de permisos de notificación para el selector de canales.
// CÓMO FUNCIONA: Muestra cápsula frosted monocromática con estado activo o botón sobrio de activación.
// POR QUÉ: Diseño limpio sin saturación de color respetando el límite estricto de 199 líneas.
part of 'messaging_channel_sheet.dart';

class _PermissionStatusBar extends StatelessWidget {
  final bool hasAccess;
  final bool isDark;
  final VoidCallback onOpenSettings;

  const _PermissionStatusBar({
    required this.hasAccess,
    required this.isDark,
    required this.onOpenSettings,
  });

  /// Muestra el estado del permiso integrado al pie de la ventana sin caja anidada.
  @override
  Widget build(BuildContext context) {
    if (hasAccess) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Icon(
              Icons.check_circle_outline_rounded,
              size: 16,
              color: isDark
                  ? Colors.white.withValues(alpha: 0.72)
                  : const Color(0xFF475569),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Permiso de notificaciones activo',
                style: TextStyle(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.72)
                      : const Color(0xFF475569),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            TextButton(
              onPressed: onOpenSettings,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              ),
              child: const Text(
                'Ajustes',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 16,
            color: isDark ? Colors.white70 : const Color(0xFF475569),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Requiere acceso a notificaciones',
              style: TextStyle(
                color: isDark ? Colors.white : const Color(0xFF0F172A),
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            onPressed: onOpenSettings,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 32),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              visualDensity: VisualDensity.compact,
              side: BorderSide(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.22)
                    : Colors.black.withValues(alpha: 0.16),
              ),
            ),
            child: Text(
              'Activar',
              style: TextStyle(
                fontSize: 12,
                color: isDark ? Colors.white : const Color(0xFF0F172A),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
