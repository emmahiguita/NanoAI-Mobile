// nano_broadcast_history_card.part.dart
//
// QUÉ HACE:
// Tarjeta individual para un registro del historial de difusión por WhatsApp.
// Muestra fecha relativa, estado (Enviado/Parcial/Fallido), destinatarios y el botón 'Iniciar'.
//
// CÓMO FUNCIONA:
// - Integra colores semánticos de [AutomationVisualPalette].
// - Al pulsar 'Iniciar', cierra la hoja modal y ejecuta el callback de reenvío.
//
// POR QUÉ:
// Desacopla la representación visual de la tarjeta del contenedor modal (< 120 líneas).

part of 'nano_broadcast_history_sheet.dart';

extension _BroadcastHistoryCard on _BroadcastHistoryViewState {
  Widget _buildCard(
    BuildContext context,
    BroadcastHistoryRecord record,
    AutomationVisualPalette visual,
  ) {
    final statusColor = record.isCompleted
        ? const Color(0xFF10B981)
        : record.isPartial
        ? const Color(0xFFF59E0B)
        : const Color(0xFFEF4444);
    final statusLabel = record.isCompleted
        ? 'Enviado'
        : record.isPartial
        ? 'Parcial'
        : 'Fallido';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: visual.isDark
            ? visual.cardStart.withValues(alpha: 0.5)
            : visual.inputFill.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: statusColor,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                statusLabel,
                style: TextStyle(
                  color: statusColor,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
              const Spacer(),
              Text(
                _formatDate(record.createdAt),
                style: TextStyle(color: visual.textMuted, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Destinatarios: ${record.recipients.join(', ')}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: visual.text,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            record.text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: visual.textMuted, fontSize: 13),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: visual.accent,
                foregroundColor: visual.onAccent,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.play_arrow_rounded, size: 18),
              label: const Text(
                'Iniciar',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              onPressed: () {
                Navigator.of(context).pop();
                widget.onStart(record);
              },
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 60) return 'Hace ${diff.inMinutes}m';
    if (diff.inHours < 24) return 'Hace ${diff.inHours}h';
    return '${dt.day}/${dt.month} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }
}
