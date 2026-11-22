part of 'nano_multimedia_contact_picker_sheet.dart';

/// QUÉ HACE:
/// Lista deslizable de contactos de WhatsApp para [RecipientPickerSheet].
///
/// CÓMO FUNCIONA:
/// - Muestra estados: permiso desactivado, carga, vacío y lista filtrada.
/// - Permite solicitar permiso READ_CONTACTS o elegir un contacto vía ACTION_PICK.
///
/// POR QUÉ:
/// - Garantiza que el usuario pueda autorizar el acceso o elegir contactos (< 150 líneas).
class _RecipientPickerList extends StatelessWidget {
  const _RecipientPickerList({
    required this.contactsAsync,
    required this.filteredContacts,
    required this.selectedNames,
    required this.onToggleContact,
    required this.accentColor,
    required this.isDark,
    required this.hasPermission,
    required this.onRequestPermission,
    required this.onPickSingleContact,
    this.rawQuery = '',
  });

  final AsyncValue<List<WhatsAppContact>> contactsAsync;
  final List<WhatsAppContact> filteredContacts;
  final Set<String> selectedNames;
  final ValueChanged<String> onToggleContact;
  final Color accentColor;
  final bool isDark;
  final bool hasPermission;
  final VoidCallback onRequestPermission;
  final VoidCallback onPickSingleContact;
  final String rawQuery;

  @override
  Widget build(BuildContext context) {
    if (!hasPermission) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                CupertinoIcons.person_crop_circle_badge_exclam,
                size: 36,
                color: accentColor,
              ),
              const SizedBox(height: 8),
              Text(
                'Permiso de agenda desactivado',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white : Colors.black87,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Activa el permiso para buscar contactos o selecciona uno puntual.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  color: isDark ? Colors.white54 : Colors.black54,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OutlinedButton(
                    onPressed: onPickSingleContact,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      minimumSize: const Size(0, 32),
                    ),
                    child: const Text('Elegir uno', style: TextStyle(fontSize: 11)),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: onRequestPermission,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accentColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      minimumSize: const Size(0, 32),
                    ),
                    child: const Text('Permitir', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return contactsAsync.when(
      loading: () => const Center(
        child: Padding(padding: EdgeInsets.all(36), child: CupertinoActivityIndicator(radius: 14)),
      ),
      error: (err, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Error al cargar contactos: $err',
            style: TextStyle(fontSize: 13, color: isDark ? Colors.white60 : Colors.black54),
          ),
        ),
      ),
      data: (_) {
        if (filteredContacts.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    CupertinoIcons.search,
                    size: 32,
                    color: isDark ? Colors.white30 : Colors.black26,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'No se encontraron contactos.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: isDark ? Colors.white60 : Colors.black54,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: [
                      if (rawQuery.length >= 2 && !selectedNames.contains(rawQuery))
                        FilledButton.tonalIcon(
                          onPressed: () => onToggleContact(rawQuery),
                          icon: const Icon(Icons.person_add_alt_1_rounded, size: 14),
                          label: Text('Agregar "$rawQuery"', style: const TextStyle(fontSize: 11)),
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            minimumSize: const Size(0, 30),
                          ),
                        ),
                      OutlinedButton.icon(
                        onPressed: onPickSingleContact,
                        icon: const Icon(CupertinoIcons.person_badge_plus, size: 14),
                        label: const Text('Elegir de agenda', style: TextStyle(fontSize: 11)),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          minimumSize: const Size(0, 30),
                        ),
                      ),
                    ],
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
