part of 'whatsapp_contact_card.dart';

/// Control individual minimalista que persiste el estado de atención sin iconos decorativos.
extension _WhatsAppContactStateButton on _WhatsAppContactCardState {
  /// Persiste la misma pausa durable que el lote y actualiza la versión reactiva al instante.
  Widget _buildStateButton(
    bool isBotActive,
    bool isDark,
    dynamic colors,
    dynamic ownershipStore,
  ) {
    final contact = widget.contact;
    final activeDot = isDark
        ? const Color(0xFF38BDF8)
        : const Color(0xFF0284C7);
    final inactiveDot = isDark ? Colors.white38 : const Color(0xFF94A3B8);

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: _saving
          ? null
          : () async {
              setState(() => _saving = true);
              try {
                await setContactOwnership(
                  ownershipStore,
                  contact,
                  isBotActive ? ConversationOwner.human : ConversationOwner.bot,
                );
                if (mounted) {
                  ref.read(contactOwnershipVersionProvider.notifier).state++;
                }
              } catch (_) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'No se pudo guardar el estado del contacto.',
                      ),
                    ),
                  );
                }
              } finally {
                if (mounted) setState(() => _saving = false);
              }
            },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: isBotActive
              ? activeDot.withValues(alpha: isDark ? 0.14 : 0.1)
              : (isDark
                    ? Colors.white.withValues(alpha: 0.04)
                    : const Color(0xFFF1F5F9)),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isBotActive
                ? activeDot.withValues(alpha: 0.45)
                : (isDark ? Colors.white12 : const Color(0xFFCBD5E1)),
            width: 0.8,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isBotActive ? activeDot : inactiveDot,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              isBotActive ? 'Activo' : 'Pausado',
              style: TextStyle(
                color: isBotActive
                    ? (isDark ? Colors.white : const Color(0xFF0369A1))
                    : (isDark ? Colors.white60 : colors.onSurfaceVariant),
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
