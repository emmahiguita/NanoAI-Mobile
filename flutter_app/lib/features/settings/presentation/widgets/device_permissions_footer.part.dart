part of 'device_permissions_section.dart';

/// Pie de la sección de permisos: botón de concesión masiva o estado completo.
class _DevicePermissionsFooter extends StatelessWidget {
  const _DevicePermissionsFooter({
    required this.granted,
    required this.total,
    required this.busy,
    required this.hasLimited,
    required this.colors,
    required this.onGrantAll,
  });

  final int granted;
  final int total;
  final bool busy;
  final bool hasLimited;
  final NanoColors colors;
  final VoidCallback onGrantAll;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    if (granted < total) {
      // Calcula el color de primer plano y lo aplica explícitamente al texto para
      // que `labelMedium.color` (onSurfaceVariant) no opaque el contraste del botón.
      final fg = NanoPaletteBrightness.foreground(colors.primary);
      return SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: busy ? null : onGrantAll,
          icon: Icon(CupertinoIcons.checkmark_shield, size: 16, color: fg),
          label: Text(
            busy ? 'Verificando…' : 'Conceder permisos pendientes',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.labelMedium?.copyWith(
              color: fg,
              fontWeight: FontWeight.w600,
            ),
          ),
          style: FilledButton.styleFrom(
            backgroundColor: colors.primary,
            foregroundColor: fg,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          ),
        ),
      );
    }
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(CupertinoIcons.check_mark_circled, size: 14, color: colors.primary),
        const SizedBox(width: 6),
        Text(
          hasLimited ? 'Todos los accesos concedidos' : 'Accesos disponibles',
          style: textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
        ),
      ],
    );
  }
}

/// Abre la pantalla de permisos Android correspondiente a [key].
Future<bool> _openAndroidPermission(NanoRuntimeApi runtime, String key) =>
    switch (key) {
      'microphone' || 'media' => runtime.requestRuntimePermissions(),
      'accessibility' => runtime.openAccessibilitySettings(),
      'notificationAccess' => runtime.openNotificationAccessSettings(),
      'allFiles' => runtime.openAllFilesAccessSettings(),
      _ => runtime.openAppPermissionSettings(),
    };
