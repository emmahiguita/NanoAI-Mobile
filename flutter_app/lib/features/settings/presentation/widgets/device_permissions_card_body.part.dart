part of 'device_permissions_section.dart';

/// Cuerpo visual de la tarjeta de permisos del dispositivo con filas separadas y altura uniforme.
///
/// 1. Qué hace: Renderiza el encabezado con contador de permisos activos, la lista vertical
///    de permisos con separadores y el botón de acción global.
/// 2. Para qué sirve: Separa la vista declarativa de la lógica de ciclo de vida Android (SRP).
/// 3. Cómo funciona: Recorre [labels] generando filas de al menos 44 px de alto con chips de
///    estado ("Activo" / "Pendiente") y divisores sutiles.
/// 4. Entradas y salidas: Recibe [colors], [labels], [status], [busy], [message] y callbacks
///    [onOpenSingle] y [onGrantAll].
/// 5. Dependencias: [AutomationSectionLabel], [AutomationSurfaceCard] y tokens [NanoColors].
/// 6. Estado modificado: Inmutable; delega eventos táctiles al estado padre.
/// 7. Errores controlados: Deshabilita interacciones mientras [busy] es `true`.
/// 8. Responsabilidad arquitectónica: Subcomponente de presentación de `DevicePermissionsSection`.
class _DevicePermissionsCardBody extends StatelessWidget {
  final NanoColors colors;
  final Map<String, (String, IconData)> labels;
  final Map<String, bool> status;
  final bool busy;
  final String? message;
  final ValueChanged<String> onOpenSingle;
  final VoidCallback onGrantAll;

  const _DevicePermissionsCardBody({
    required this.colors,
    required this.labels,
    required this.status,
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AutomationSectionLabel('Permisos del dispositivo'),
        AutomationSurfaceCard(
          padding: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(12),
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
                      color: colors.outlineVariant.withValues(alpha: 0.18),
                    ),
                  _buildPermissionRow(entries[i]),
                ],
                const SizedBox(height: 8),
                _buildFooterAction(granted),
                if (message != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    message!,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: colors.onSurfaceVariant,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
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
          border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.3), width: 0.6),
        ),
        child: Text(
          '$granted/${labels.length} activos',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: granted == labels.length ? colors.primary : colors.onSurfaceVariant,
          ),
        ),
      ),
    ],
  );

  /// Renderiza una fila individual de permiso con altura mínima uniforme de 44 px.
  Widget _buildPermissionRow(MapEntry<String, (String, IconData)> entry) {
    final isGranted = status[entry.key] == true;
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
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: colors.surfaceVariant.withValues(alpha: 0.40),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  isGranted ? 'Activo' : 'Pendiente',
                  style: TextStyle(fontFamily: 'Inter', fontSize: 11, fontWeight: FontWeight.w600, color: stateColor),
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded, size: 14, color: colors.onSurfaceVariant.withValues(alpha: 0.6)),
            ],
          ),
        ),
      ),
    );
  }

  /// Construye el botón de concesión masiva o el indicador de completitud.
  Widget _buildFooterAction(int granted) => granted < labels.length
      ? SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: busy ? null : onGrantAll,
            icon: const Icon(Icons.verified_user_rounded, size: 15),
            label: Text(
              busy ? 'Verificando…' : 'Conceder permisos pendientes',
              style: const TextStyle(fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w600),
            ),
            style: FilledButton.styleFrom(
              backgroundColor: colors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 9),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        )
      : Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle_rounded, size: 14, color: colors.primary),
            const SizedBox(width: 6),
            Text(
              'Todos los accesos concedidos',
              style: TextStyle(fontFamily: 'Inter', fontSize: 11.5, fontWeight: FontWeight.w500, color: colors.onSurfaceVariant),
            ),
          ],
        );
}
