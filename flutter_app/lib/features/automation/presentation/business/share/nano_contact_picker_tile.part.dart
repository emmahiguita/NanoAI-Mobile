part of 'nano_contact_picker_sheet.dart';

/// Ítem visual de contacto para NanoContactPickerSheet.
///
/// QUÉ HACE:
/// - Renderiza el avatar, nombre, número formateado, estado de selección e indicador WhatsApp.
///
/// POR QUÉ:
/// - Mantiene la responsabilidad de presentación de celdas aislada y bajo 120 líneas.
class _NanoContactPickerTile extends StatelessWidget {
  final WhatsAppContact contact;
  final bool isSelected;
  final WidgetRef ref;
  final bool isDark;
  final dynamic colors;
  final ValueChanged<WhatsAppContact> onContactSelected;

  const _NanoContactPickerTile({
    required this.contact,
    required this.isSelected,
    required this.ref,
    required this.isDark,
    required this.colors,
    required this.onContactSelected,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: Stack(
        clipBehavior: Clip.none,
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: contact.isWhatsAppVerified
                ? const Color(0xFF25D366).withValues(alpha: 0.18)
                : (isDark ? Colors.white12 : Colors.black12),
            child: Icon(
              contact.isBusiness ? Icons.storefront_rounded : Icons.person_rounded,
              size: 19,
              color: contact.isWhatsAppVerified
                  ? const Color(0xFF25D366)
                  : (isDark ? Colors.white70 : colors.onSurface),
            ),
          ),
          if (isSelected)
            const Positioned(
              right: -2,
              bottom: -2,
              child: CircleAvatar(
                radius: 8,
                backgroundColor: Color(0xFF22C55E),
                child: Icon(Icons.check, size: 10, color: Colors.white),
              ),
            ),
        ],
      ),
      title: Text(
        contact.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 14,
          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
          color: isDark ? Colors.white : colors.onSurface,
        ),
      ),
      subtitle: Text(
        contact.number,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11,
          color: isDark ? Colors.white54 : colors.onSurfaceVariant,
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildStatusBadge(),
          const SizedBox(width: 8),
          Icon(
            isSelected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
            size: 21,
            color: isSelected ? const Color(0xFF22C55E) : (isDark ? Colors.white30 : Colors.black26),
          ),
        ],
      ),
      onTap: () => onContactSelected(contact),
    );
  }

  Widget _buildStatusBadge() {
    if (contact.isWhatsAppVerified) {
      final label = contact.isBusiness ? 'WA Business' : 'En agenda';
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
        decoration: BoxDecoration(
          color: const Color(0xFF25D366).withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF15803D)),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: isDark ? Colors.white10 : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        'Chat directo',
        style: TextStyle(fontSize: 10, color: isDark ? Colors.white60 : Colors.black54),
      ),
    );
  }
}
