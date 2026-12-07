// models_desktop_endpoint_chip.part.dart — Chip de estado de servidor IA local sondeado por Rust (< 60 líneas).
part of 'models_desktop_rust_scanner_card.dart';

/// Renderiza un indicador compacto en línea/inactivo para cada servidor IA local sondeado.
Widget _buildRustEndpointChip(NanoColors c, DesktopLocalEndpointStatus ep) {
  final tone = ep.online ? c.success : c.onSurfaceVariant;
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2.5),
    decoration: BoxDecoration(
      color: tone.withValues(alpha: ep.online ? 0.14 : 0.08),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(
        color: (ep.online ? c.success : c.outlineVariant)
            .withValues(alpha: ep.online ? 0.45 : 0.25),
        width: 0.7,
      ),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 5,
          height: 5,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: tone.withValues(alpha: ep.online ? 1.0 : 0.45),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          ep.label,
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 9.8,
            fontWeight: FontWeight.w600,
            color: ep.online ? c.onSurface : c.onSurfaceVariant,
          ),
        ),
      ],
    ),
  );
}
