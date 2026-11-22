part of 'personalization_studio_screen.dart';

/// PERSONALIZATION-STUDIO-CONTACTS-TAB — Pestaña de Contactos y Políticas de Agente.
///
/// **QUÉ HACE:**
/// Gestiona la asignación del Agente EMMA a contactos individuales o globales,
/// permitiendo configurar retardos de respuesta (delay) y vincular conversaciones reales.
///
/// **CÓMO FUNCIONA:**
/// Integra WhatsAppReplyDelayCard, selector de perfiles vinculados, botón de creación
/// de contactos manuales y menú contextual para asociar identidades de mensajería.
///
/// **POR QUÉ:**
/// Separa la gestión de relaciones de la pantalla principal, garantizando código mantenible,
/// modular y estrictamente menor a 200 líneas de código.
class _PersonalizationStudioContactsTab extends StatelessWidget {
  final List<_Scope> contacts;
  final bool canEdit;
  final VoidCallback onImport;
  final VoidCallback onNewContact;
  final ValueChanged<_Scope> onSelectAndEdit;
  final ValueChanged<_Scope> onBind;
  final ValueChanged<_Scope> onDelete;

  const _PersonalizationStudioContactsTab({
    required this.contacts,
    required this.canEdit,
    required this.onImport,
    required this.onNewContact,
    required this.onSelectAndEdit,
    required this.onBind,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = NanoThemeExtension.of(context).colors;
    final cardFill = isDark
        ? const Color(0x10FFFFFF)
        : colors.surfaceVariant.withValues(alpha: 0.85);
    final cardBorder = isDark ? const Color(0x22FFFFFF) : colors.outline;

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 90),
      children: [
        _LearnBanner(onImport: !canEdit ? null : onImport),
        const WhatsAppReplyDelayCard(),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: isDark
                ? const Color(0x0CFFFFFF)
                : colors.surfaceVariant.withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isDark ? const Color(0x1FFFFFFF) : colors.outline,
              width: 0.8,
            ),
          ),
          child: Text(
            'Solo las conversaciones vinculadas reciben su estilo específico. Si falta un contacto, recibe un mensaje suyo para obtener su identidad de forma segura.',
            style: TextStyle(
              fontSize: 10,
              color: isDark ? Colors.white70 : colors.onSurfaceVariant,
              height: 1.25,
            ),
          ),
        ),
        const SizedBox(height: 4),
        OutlinedButton.icon(
          onPressed: !canEdit ? null : onNewContact,
          icon: const Icon(
            Icons.person_search_rounded,
            size: 14,
            color: Color(0xFF25D366),
          ),
          label: Text(
            'Reconocer contacto con WhatsApp',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white : colors.onSurface,
            ),
          ),
          style: OutlinedButton.styleFrom(
            side: BorderSide(
              color: isDark ? Colors.white12 : colors.outlineVariant,
            ),
            backgroundColor: const Color(0x1025D366),
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
        for (final contact in contacts)
          Card(
            margin: const EdgeInsets.only(bottom: 6),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(9),
              side: BorderSide(color: cardBorder, width: 0.7),
            ),
            color: cardFill,
            child: ListTile(
              dense: true,
              title: Text(
                contact.label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white : colors.onSurface,
                ),
              ),
              subtitle: Text(
                '${contact.id.startsWith('contact:') ? 'Vinculado' : 'Sin vincular'} · ${contact.profile?.facts['styleRegister'] ?? 'neutral'} · ${contact.profile?.facts['learnStyle'] == 'false' ? 'No usar para estilo' : 'Importación permitida'}',
                style: TextStyle(
                  fontSize: 9.5,
                  color: isDark ? Colors.white60 : colors.onSurfaceVariant,
                ),
              ),
              onTap: !canEdit ? null : () => onSelectAndEdit(contact),
              trailing: IconButton(
                icon: const Icon(Icons.more_vert_rounded, size: 18),
                onPressed: !canEdit
                    ? null
                    : () {
                        showNanoGlassWindow<void>(
                          context: context,
                          useRootNavigator: true,
                          builder: (ctx) => SafeArea(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (!contact.id.startsWith('contact:'))
                                  ListTile(
                                    dense: true,
                                    leading: const Icon(Icons.link_rounded),
                                    title: const Text(
                                      'Vincular a conversación',
                                    ),
                                    onTap: () {
                                      Navigator.pop(ctx);
                                      onBind(contact);
                                    },
                                  ),
                                if (contact.profile != null)
                                  ListTile(
                                    dense: true,
                                    leading: const Icon(
                                      Icons.delete_outline,
                                      color: Colors.redAccent,
                                    ),
                                    title: const Text(
                                      'Eliminar perfil',
                                      style: TextStyle(color: Colors.redAccent),
                                    ),
                                    onTap: () {
                                      Navigator.pop(ctx);
                                      onDelete(contact);
                                    },
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
              ),
            ),
          ),
      ],
    );
  }
}
