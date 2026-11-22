part of 'nano_contact_picker_sheet.dart';

/// Lista y buscador de contactos de la libreta para NanoContactPickerSheet.
///
/// QUÉ HACE:
/// - Presenta contactos reales con WhatsApp verificado prioritarios, deduplicados por número y nombre.
/// - Conecta el estado de selección interactiva con [selectedContacts].
///
/// POR QUÉ:
/// - Mantiene la presentación de la agenda desacoplada del contenedor Glass (< 125 líneas).
class _NanoContactPickerList extends ConsumerWidget {
  final String searchQuery;
  final Set<WhatsAppContact> selectedContacts;
  final ValueChanged<WhatsAppContact> onContactSelected;

  const _NanoContactPickerList({
    required this.searchQuery,
    required this.selectedContacts,
    required this.onContactSelected,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = NanoThemeExtension.of(context).colors;
    final hasPermAsync = ref.watch(contactsPermissionProvider);

    return hasPermAsync.when(
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: CircularProgressIndicator(strokeWidth: 2.2),
        ),
      ),
      error: (_, __) => _NanoContactPickerPermissionCard(onContactSelected: onContactSelected),
      data: (hasPermission) {
        if (!hasPermission) {
          return _NanoContactPickerPermissionCard(onContactSelected: onContactSelected);
        }
        return _buildContactsList(context, ref, isDark, colors);
      },
    );
  }

  List<WhatsAppContact> _deduplicateVerifiedContacts(List<WhatsAppContact> raw) {
    final seenPhones = <String>{};
    final seenNames = <String>{};
    final verified = <WhatsAppContact>[];
    final others = <WhatsAppContact>[];
    for (final c in raw) {
      final nameKey = c.name.trim().toLowerCase();
      if (nameKey.isEmpty) continue;
      final digits = c.number.replaceAll(RegExp(r'\D'), '');
      final phoneKey = digits.length >= 10 ? digits.substring(digits.length - 10) : digits;
      if (phoneKey.isNotEmpty && !seenPhones.add(phoneKey)) continue;
      if (!seenNames.add(nameKey)) continue;
      if (c.isWhatsAppVerified) {
        verified.add(c);
      } else {
        others.add(c);
      }
    }
    return [...verified, ...others];
  }

  /// Mantiene disponibles los otros destinos de envío si falla la lectura de la agenda.
  Widget _buildContactsList(
    BuildContext context,
    WidgetRef ref,
    bool isDark,
    dynamic colors,
  ) {
    final contacts = ref.watch(allWhatsAppContactsProvider);
    if (contacts.hasError && !contacts.hasValue) {
      return Center(
        child: TextButton(
          onPressed: () => ref.invalidate(allWhatsAppContactsProvider),
          child: const Text('Reintentar lectura de contactos'),
        ),
      );
    }
    final rawContacts = contacts.valueOrNull ?? const [];
    final allContacts = _deduplicateVerifiedContacts(rawContacts);
    final cleanQuery = searchQuery.trim().toLowerCase();

    final filtered = cleanQuery.isEmpty
        ? allContacts
        : allContacts.where((c) {
            return c.name.toLowerCase().contains(cleanQuery) ||
                c.number.contains(cleanQuery);
          }).toList();

    if (filtered.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: Text(
            cleanQuery.isEmpty ? 'No hay contactos disponibles' : 'Sin coincidencias para "$searchQuery"',
            style: TextStyle(
              fontSize: 12,
              color: isDark ? Colors.white54 : colors.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: filtered.length,
      itemBuilder: (context, index) {
        final contact = filtered[index];
        final isSelected = selectedContacts.any((c) => c.number == contact.number || c.name == contact.name);
        return _NanoContactPickerTile(
          contact: contact,
          isSelected: isSelected,
          ref: ref,
          isDark: isDark,
          colors: colors,
          onContactSelected: onContactSelected,
        );
      },
    );
  }
}
