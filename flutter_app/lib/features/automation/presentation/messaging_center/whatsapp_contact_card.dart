import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../domain/whatsapp_contact.dart';
import '../../personal_agent/domain/conversation_owner.dart';
import '../../application/automation_coordinator_provider.dart';
import 'messaging_contact_ownership_actions.dart';
part 'whatsapp_contact_state_button.part.dart';

/// WHATSAPP-CONTACT-CARD — Fila limpia de contacto con divisor sutil y control de estado (< 199 líneas).
///
/// **QUÉ HACE:**
/// Renderiza una fila ligera de 58 px con avatar (o indicador de selección en lote),
/// nombre, número telefónico y selector de estado («Activo» / «Pausado») con separador inferior.
class WhatsAppContactCard extends ConsumerStatefulWidget {
  final WhatsAppContact contact;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool selecting;
  final bool selected;

  const WhatsAppContactCard({
    super.key,
    required this.contact,
    required this.onTap,
    this.onLongPress,
    this.selecting = false,
    this.selected = false,
  });

  @override
  ConsumerState<WhatsAppContactCard> createState() =>
      _WhatsAppContactCardState();
}

class _WhatsAppContactCardState extends ConsumerState<WhatsAppContactCard> {
  bool _saving = false;

  static const _avatarColors = [
    Color(0xFF2563EB),
    Color(0xFF0284C7),
    Color(0xFF4F46E5),
    Color(0xFF0D9488),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final colorScheme = theme.colorScheme;
    final colors = NanoThemeExtension.of(context).colors;
    final contact = widget.contact;
    final trimmedName = contact.name.trim();
    final initial = trimmedName.isNotEmpty
        ? trimmedName[0].toUpperCase()
        : '?';
    final avatarColor =
        _avatarColors[contact.name.hashCode.abs() % _avatarColors.length];

    // Escucha selectivamente el modo y la versión de ownership para actualizarse al instante.
    final targetMode = ref.watch(
      settingsProvider.select((s) => s.waTargetContactsMode),
    );
    ref.watch(contactOwnershipVersionProvider);
    final ownershipStore = ref.watch(conversationOwnershipStoreProvider);
    final keyId = contact.jid.isNotEmpty ? contact.jid : contact.number;
    final ownership =
        ownershipStore.ownershipFor(keyId) ??
        (contact.number.isNotEmpty
            ? ownershipStore.ownershipFor(contact.number)
            : null) ??
        (contact.name.isNotEmpty
            ? ownershipStore.ownershipFor(contact.name)
            : null);

    final isBotActive = targetMode == 'selected'
        ? ownership?.owner == ConversationOwner.bot
        : !(ownership?.humanOwns ?? false);

    final subtitle = contact.number.isNotEmpty ? contact.number : contact.jid;
    final dividerColor = colorScheme.outlineVariant.withValues(
      alpha: isDark ? 0.16 : 0.35,
    );

    return Material(
      color: widget.selected
          ? colorScheme.primaryContainer.withValues(alpha: isDark ? 0.22 : 0.35)
          : Colors.transparent,
      child: InkWell(
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: dividerColor, width: 0.7)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              children: [
                _buildLeadingAvatar(colorScheme, avatarColor, initial),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        contact.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isDark ? Colors.white : colors.onSurface,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colors.onSurfaceVariant,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _buildStateButton(isBotActive, isDark, colors, ownershipStore),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLeadingAvatar(
    ColorScheme colorScheme,
    Color avatarColor,
    String initial,
  ) {
    if (widget.selecting) {
      return Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: widget.selected ? colorScheme.primary : Colors.transparent,
          border: Border.all(
            color: widget.selected
                ? colorScheme.primary
                : colorScheme.outlineVariant,
            width: 1.5,
          ),
        ),
        child: widget.selected
            ? Icon(Icons.check_rounded, size: 18, color: colorScheme.onPrimary)
            : Text(
                initial,
                style: TextStyle(
                  color: colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
      );
    }
    return CircleAvatar(
      radius: 17,
      backgroundColor: avatarColor.withValues(alpha: 0.18),
      child: Text(
        initial,
        style: TextStyle(
          color: avatarColor,
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
      ),
    );
  }
}
