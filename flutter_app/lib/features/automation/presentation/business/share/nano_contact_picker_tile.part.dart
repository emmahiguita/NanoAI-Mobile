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
            backgroundColor: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06),
            child: Icon(
              contact.isBusiness ? Icons.storefront_rounded : Icons.person_rounded,
              size: 18,
              color: isDark ? Colors.white70 : colors.onSurface,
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
          if (contact.isBusiness) ...[
            Text(
              'Business',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: isDark ? Colors.white54 : colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 8),
          ],
          Icon(
            isSelected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
            size: 20,
            color: isSelected
                ? (isDark ? Colors.white : colors.primary)
                : (isDark ? Colors.white30 : Colors.black26),
          ),
        ],
      ),
      onTap: () => onContactSelected(contact),
    );
  }
}
