/// Lista contactos y permite seleccionar uno, varios o todos para asignar agente.
/// La selección se limita a la lista filtrada que ya entrega Nano.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/whatsapp_contact.dart';
import '../../engine/agent_dependencies.dart';
import '../../engine/messaging/conversation_agent.dart';
import '../../engine/messaging/conversation_hub_providers.dart';
import '../widgets/conversation_detail_sheet.dart';
import 'whatsapp_contact_card.dart';
import 'messaging_contact_ownership_actions.dart';
import '../../personal_agent/domain/conversation_owner.dart';
import '../../application/automation_coordinator_provider.dart'
    show conversationOwnershipStoreProvider;
part 'messaging_contact_selection_actions.part.dart';
part 'messaging_contact_selection_controls.part.dart';

/// Mantiene selección efímera; solo persiste asignaciones al pulsar el botón.
class MessagingContactSelectionList extends ConsumerStatefulWidget {
  const MessagingContactSelectionList({super.key, required this.contacts});

  final List<WhatsAppContact> contacts;

  @override
  ConsumerState<MessagingContactSelectionList> createState() =>
      _MessagingContactSelectionListState();
}

class _MessagingContactSelectionListState
    extends ConsumerState<MessagingContactSelectionList> {
  final Set<String> _selected = {};
  ConversationAgentId _agent = ConversationAgentId.personal;
  bool _selecting = false;
  bool _saving = false;

  /// Mantiene seleccion y operaciones ligadas a una identidad real del contacto.
  String _contactKey(WhatsAppContact contact) =>
      contact.jid.isNotEmpty ? contact.jid : contact.number;

  List<WhatsAppContact> get _targets => widget.contacts
      .where((contact) => _selected.contains(_contactKey(contact)))
      .toList(growable: false);

  void _toggleContact(WhatsAppContact contact) {
    final key = _contactKey(contact);
    if (_saving || key.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      if (!_selected.add(key)) {
        _selected.remove(key);
      }
    });
  }

  void _selectAllVisible() {
    if (_saving) return;
    HapticFeedback.selectionClick();
    setState(() {
      _selected.addAll(
        widget.contacts.map(_contactKey).where((key) => key.isNotEmpty),
      );
    });
  }

  void _clearSelection() {
    if (_saving) return;
    HapticFeedback.selectionClick();
    setState(_selected.clear);
  }

  void _openConversation(WhatsAppContact contact) {
    final rawNumber = contact.number.replaceAll(RegExp(r'\D'), '');
    final fallbackId = rawNumber.length >= 7 ? 'phone:$rawNumber' : '';
    final convId = contact.jid.isNotEmpty ? contact.jid : fallbackId;
    final statusLabel = contact.isWhatsAppVerified
        ? (contact.isBusiness
              ? 'WhatsApp Business verificado'
              : 'WhatsApp verificado')
        : (rawNumber.length >= 7
              ? 'Contacto de agenda'
              : 'Sin número registrado');

    ConversationDetailSheet.show(
      context,
      ConversationSummaryItem(
        conversationId: convId,
        displayName: contact.name,
        packageName: contact.isBusiness ? 'com.whatsapp.w4b' : 'com.whatsapp',
        lastMessage: statusLabel,
        lastAtMs: DateTime.now().millisecondsSinceEpoch,
        agentId: contact.isBusiness
            ? ConversationAgentId.business
            : ConversationAgentId.personal,
      ),
    );
  }

  /// Usa extensión fija de 58 px para lograr cálculo de scroll en O(1) y máxima fluidez.
  @override
  Widget build(BuildContext context) => SliverMainAxisGroup(
    slivers: [
      if (widget.contacts.isNotEmpty)
        SliverToBoxAdapter(child: _buildSelectionControls()),
      SliverFixedExtentList.builder(
        itemExtent: 58.0,
        addAutomaticKeepAlives: false,
        addRepaintBoundaries: true,
        itemCount: widget.contacts.length,
        itemBuilder: (context, index) => _buildContact(widget.contacts[index]),
      ),
    ],
  );

  // Integra el estado de selección dentro de la fila y permite iniciar selección con pulsación larga.
  Widget _buildContact(WhatsAppContact contact) {
    final key = _contactKey(contact);
    final selected = _selecting && _selected.contains(key);
    return KeyedSubtree(
      key: ValueKey(key.isNotEmpty ? key : contact.name),
      child: IgnorePointer(
        ignoring: _saving,
        child: WhatsAppContactCard(
          contact: contact,
          selecting: _selecting,
          selected: selected,
          onTap: _selecting
              ? () => _toggleContact(contact)
              : () => _openConversation(contact),
          onLongPress: _selecting
              ? () => _toggleContact(contact)
              : () {
                  setState(() => _selecting = true);
                  _toggleContact(contact);
                },
        ),
      ),
    );
  }
}
