part of 'nano_multimedia_contact_picker_sheet.dart';

/// Celda de contacto estilo menú lista iOS con checkmark circular interactivo.
///
/// QUÉ HACE:
/// - Muestra avatar con gradiente semántico (grupo o persona) y detalles de contacto.
/// - Implementa el checkmark circular auténtico de iOS con rebote táctil y respuesta completa al tap.
///
/// CÓMO SE CONECTA:
/// - Utilizado por el [ListView.separated] dentro de [RecipientPickerSheet].
///
/// POR QUÉ:
/// - Sustituye el CheckboxListTile rígido de Android por una lista iOS inmersiva (< 115 líneas).
class _RecipientPickerTile extends StatelessWidget {
  const _RecipientPickerTile({
    required this.contact,
    required this.isSelected,
    required this.onTap,
    required this.accentColor,
    required this.isDark,
  });

  final WhatsAppContact contact;
  final bool isSelected;
  final VoidCallback onTap;
  final Color accentColor;
  final bool isDark;

  String _getInitials(String name) {
    final clean = name.trim();
    if (clean.isEmpty) return '?';
    final parts = clean.split(RegExp(r'\s+'));
    if (parts.length >= 2 && parts[0].isNotEmpty && parts[1].isNotEmpty) {
      final first = parts[0][0].toUpperCase();
      final second = parts[1][0].toUpperCase();
      if (RegExp(r'[A-Z]').hasMatch(first) && RegExp(r'[A-Z]').hasMatch(second)) {
        return '$first$second';
      }
    }
    return clean.isNotEmpty && RegExp(r'[A-Za-z]').hasMatch(clean[0])
        ? clean[0].toUpperCase()
        : '';
  }

  @override
  Widget build(BuildContext context) {
    final initials = contact.isGroup ? '' : _getInitials(contact.name);

    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? accentColor.withValues(alpha: isDark ? 0.10 : 0.07)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            // 1. Avatar estilo iOS con gradiente
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: contact.isGroup
                      ? const [Color(0xFF0284C7), Color(0xFF38BDF8)]
                      : const [Color(0xFF059669), Color(0xFF10B981)],
                ),
                boxShadow: [
                  BoxShadow(
                    color: (contact.isGroup
                            ? const Color(0xFF0284C7)
                            : const Color(0xFF059669))
                        .withValues(alpha: 0.25),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Center(
                child: contact.isGroup
                    ? const Icon(CupertinoIcons.person_3_fill, size: 17, color: Colors.white)
                    : (initials.isNotEmpty
                        ? Text(
                            initials,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              letterSpacing: -0.2,
                            ),
                          )
                        : const Icon(CupertinoIcons.person_fill, size: 17, color: Colors.white)),
              ),
            ),
            const SizedBox(width: 12),

            // 2. Información del contacto
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    contact.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    contact.isGroup
                        ? 'Grupo de WhatsApp'
                        : (contact.number.isNotEmpty ? contact.number : 'WhatsApp verificado'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: isDark ? Colors.white54 : Colors.black54,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),

            // 3. Checkmark circular iOS real
            AnimatedScale(
              scale: isSelected ? 1.05 : 1.0,
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOutBack,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 23,
                height: 23,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isSelected ? accentColor : Colors.transparent,
                  border: Border.all(
                    color: isSelected
                        ? accentColor
                        : (isDark ? Colors.white30 : Colors.black26),
                    width: isSelected ? 0 : 1.8,
                  ),
                ),
                child: isSelected
                    ? const Icon(
                        Icons.check_rounded,
                        size: 15,
                        color: Colors.white,
                      )
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
