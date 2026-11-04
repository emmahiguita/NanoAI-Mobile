part of 'nano_multimedia_contact_picker_sheet.dart';

/// Lista deslizable con rebote iOS de contactos de WhatsApp para [RecipientPickerSheet].
///
/// QUÉ HACE:
/// - Muestra los estados de carga, error, vacío y lista de contactos filtrados.
/// - Conecta cada elemento con [_RecipientPickerTile] para selección interactiva.
///
/// CÓMO SE CONECTA:
/// - Incrustado en el cuerpo flexible de [RecipientPickerSheet].
///
/// POR QUÉ:
/// - Separa la renderización de la lista de contactos del contenedor principal (< 115 líneas).
class _RecipientPickerList extends StatelessWidget {
  const _RecipientPickerList({
    required this.contactsAsync,
    required this.filteredContacts,
    required this.selectedNames,
    required this.onToggleContact,
    required this.accentColor,
    required this.isDark,
  });

  final AsyncValue<List<WhatsAppContact>> contactsAsync;
  final List<WhatsAppContact> filteredContacts;
  final Set<String> selectedNames;
  final ValueChanged<String> onToggleContact;
  final Color accentColor;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return contactsAsync.when(
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.all(36),
          child: CupertinoActivityIndicator(radius: 14),
        ),
      ),
      error: (err, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Error al cargar contactos: $err',
            style: TextStyle(
              fontSize: 13,
              color: isDark ? Colors.white60 : Colors.black54,
            ),
          ),
        ),
      ),
      data: (_) {
        if (filteredContacts.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    CupertinoIcons.search,
                    size: 36,
                    color: isDark ? Colors.white30 : Colors.black26,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'No se encontraron contactos de WhatsApp.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: isDark ? Colors.white60 : Colors.black54,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return ListView.separated(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(10, 4, 10, 12),
          itemCount: filteredContacts.length,
          separatorBuilder: (_, __) => Divider(
            height: 1,
            indent: 62,
            endIndent: 12,
            color: isDark
                ? Colors.white.withValues(alpha: 0.07)
                : Colors.black.withValues(alpha: 0.05),
          ),
          itemBuilder: (ctx, idx) {
            final c = filteredContacts[idx];
            final isChecked = selectedNames.contains(c.name);
            return _RecipientPickerTile(
              contact: c,
              isSelected: isChecked,
              onTap: () => onToggleContact(c.name),
              accentColor: accentColor,
              isDark: isDark,
            );
          },
        );
      },
    );
  }
}
