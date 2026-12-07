part of 'device_permissions_section.dart';

/// Etiquetas de los permisos que iOS expone mediante sus APIs públicas.
const _iosDevicePermissionLabels = <String, (String, IconData)>{
  'microphone': ('Micrófono para dictado', CupertinoIcons.mic),
  'speech': ('Reconocimiento de voz', CupertinoIcons.waveform),
  'camera': ('Cámara', CupertinoIcons.camera),
  'photos': ('Fototeca', CupertinoIcons.photo_on_rectangle),
  'contacts': ('Contactos para mensajería', CupertinoIcons.person_2),
  'location': ('Ubicación para el clima', CupertinoIcons.location),
  'shortcuts': ('Automatizaciones con Atajos de Siri', CupertinoIcons.bolt),
};

/// Presenta permisos con filas táctiles de al menos 44 puntos y bloquea las acciones durante una solicitud.
class _DevicePermissionsCardBody extends StatelessWidget {
  final NanoColors colors;
  final Map<String, (String, IconData)> labels;
  final Map<String, bool> status;
  final Set<String> limited;
  final bool busy;
  final String? message;
  final ValueChanged<String> onOpenSingle;
  final VoidCallback onGrantAll;

  const _DevicePermissionsCardBody({
    required this.colors,
    required this.labels,
    required this.status,
    required this.limited,
    required this.busy,
    required this.message,
    required this.onOpenSingle,
    required this.onGrantAll,
  });

  /// Construye la superficie de permisos con separadores y botón de concesión rápida.
  @override
  Widget build(BuildContext context) {
    final granted = status.values.where((v) => v).length;
    final entries = labels.entries.toList(growable: false);

    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(granted),
              const SizedBox(height: 8),
              for (var i = 0; i < entries.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    thickness: 0.6,
                    color: colors.outlineVariant.withValues(alpha: 0.22),
                  ),
                _buildPermissionRow(entries[i]),
              ],
              const SizedBox(height: 8),
              _buildFooterAction(granted),
              if (message != null) ...[
                const SizedBox(height: 6),
                Text(
                  message!,
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// Renderiza la cabecera con el título de la tarjeta y el badge de conteo activo.
  Widget _buildHeader(int granted) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(
        'Accesos del sistema',
        style: TextStyle(
          fontFamily: 'Inter',
          color: colors.onSurface,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
        decoration: BoxDecoration(
          color: colors.surfaceVariant.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: colors.outlineVariant.withValues(alpha: 0.3),
            width: 0.6,
          ),
        ),
        child: Text(
          '$granted/${labels.length} activos',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: granted == labels.length
                ? colors.primary
                : colors.onSurfaceVariant,
          ),
        ),
      ),
    ],
  );

  /// Renderiza una fila individual de permiso con altura mínima uniforme de 44 px.
  Widget _buildPermissionRow(MapEntry<String, (String, IconData)> entry) {
    final isGranted = status[entry.key] == true;
    final stateLabel = entry.key == 'shortcuts'
        ? (isGranted ? 'Abrir' : 'No disponible')
        : limited.contains(entry.key)
        ? 'Limitado'
        : (isGranted ? 'Activo' : 'Pendiente');
    final stateColor = isGranted ? colors.primary : colors.onSurfaceVariant;
    return InkWell(
      onTap: busy ? null : () => onOpenSingle(entry.key),
      borderRadius: BorderRadius.circular(8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Row(
            children: [
              Icon(entry.value.$2, size: 16, color: stateColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  entry.value.$1,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: colors.onSurface,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              Text(
                stateLabel,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: stateColor,
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                CupertinoIcons.chevron_right,
                size: 16,
                color: colors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Construye el botón de concesión masiva o el indicador de completitud.
  Widget _buildFooterAction(int granted) => _DevicePermissionsFooter(
    granted: granted,
    total: labels.length,
    busy: busy,
    hasLimited: limited.isEmpty,
    colors: colors,
    onGrantAll: onGrantAll,
  );
}
