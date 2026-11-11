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

  @override
  Widget build(BuildContext context) {
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.06);

    if (hasAccess) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isDark
              ? Colors.white.withValues(alpha: 0.04)
              : Colors.black.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor, width: 0.8),
        ),
        child: Row(
          children: [
            Icon(
              Icons.check_circle_outline_rounded,
              size: 15,
              color: isDark
                  ? Colors.white.withValues(alpha: 0.70)
                  : const Color(0xFF475569),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Acceso a notificaciones activo',
                style: TextStyle(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.70)
                      : const Color(0xFF475569),
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            GestureDetector(
              onTap: onOpenSettings,
              child: Text(
                'Ajustes',
                style: TextStyle(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.55)
                      : const Color(0xFF64748B),
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.04)
            : Colors.black.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.10)
              : Colors.black.withValues(alpha: 0.08),
          width: 0.8,
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 16,
            color: isDark ? Colors.white70 : const Color(0xFF475569),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Requiere acceso a notificaciones',
              style: TextStyle(
                color: isDark ? Colors.white : const Color(0xFF0F172A),
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            onPressed: onOpenSettings,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 30),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              visualDensity: VisualDensity.compact,
              side: BorderSide(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.20)
                    : Colors.black.withValues(alpha: 0.15),
              ),
            ),
            child: Text(
              'Activar',
              style: TextStyle(
                fontSize: 11.5,
                color: isDark ? Colors.white : const Color(0xFF0F172A),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
