import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../../core/theme/design_tokens.dart';
import '../../../../../core/widgets/glass_surface.dart';
import '../../../application/nano_share_coordinator.dart';
import '../../../application/whatsapp_contacts_provider.dart';
import '../../../domain/nano_share_payload.dart';
import '../../../domain/whatsapp_contact.dart';

part 'nano_contact_picker_header.part.dart';
part 'nano_contact_picker_apps.part.dart';
part 'nano_contact_picker_permission_card.part.dart';
part 'nano_contact_picker_recents.part.dart';
part 'nano_contact_picker_list.part.dart';
part 'nano_contact_picker_tile.part.dart';

/// Hoja modal de compartición contextual y selección multi-destinatario de Nano Mobile.
///
/// QUÉ HACE:
/// - Permite seleccionar uno, dos o todos los destinatarios para enviar fotos, videos, PDFs o mensajes.
/// - Despliega un panel Glass flotante profesional sin solapamientos de teclado ni de navegación.
///
/// POR QUÉ:
/// - Despacha de forma masiva o individual mediante cascada nativa Fast-Chain (< 175 líneas).
class NanoContactPickerSheet extends ConsumerStatefulWidget {
  final NanoSharePayload payload;

  const NanoContactPickerSheet({
    super.key,
    required this.payload,
  });

  @override
  ConsumerState<NanoContactPickerSheet> createState() =>
      _NanoContactPickerSheetState();
}

class _NanoContactPickerSheetState extends ConsumerState<NanoContactPickerSheet> {
  final _searchController = TextEditingController();
  final Set<WhatsAppContact> _selected = {};
  String _searchQuery = '';
  String? _preferredPackage;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _toggleContact(WhatsAppContact contact) {
    HapticFeedback.selectionClick();
    setState(() {
      final existing = _selected.firstWhere(
        (c) => (c.number.isNotEmpty && c.number == contact.number) || c.name == contact.name,
        orElse: () => const WhatsAppContact(id: '', name: '', number: '', jid: ''),
      );
      if (existing.name.isNotEmpty || existing.number.isNotEmpty) {
        _selected.remove(existing);
      } else {
        _selected.add(contact);
      }
    });
  }

  void _selectAll(List<WhatsAppContact> all) {
    HapticFeedback.mediumImpact();
    setState(() {
      if (_selected.length >= all.length) {
        _selected.clear();
      } else {
        _selected.addAll(all);
      }
    });
  }

  void _onSend() {
    if (_selected.isEmpty) return;
    HapticFeedback.mediumImpact();
    FocusScope.of(context).unfocus();
    Navigator.of(context).pop();
    NanoShareCoordinator.dispatchToRecipients(
      context: context,
      contacts: _selected.toList(),
      payload: widget.payload,
      ref: ref,
      preferredPackage: _preferredPackage,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final media = MediaQuery.of(context);
    final maxHeight = media.size.height * 0.76;
    final allContacts =
        ref.watch(allWhatsAppContactsProvider).valueOrNull ?? const [];

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: GlassSurface(
        radius: 16,
        blur: 24,
        opacity: isDark ? 0.92 : 0.97,
        padding: EdgeInsets.zero,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _NanoContactPickerHeader(
              payload: widget.payload,
              searchController: _searchController,
              searchQuery: _searchQuery,
              selectedCount: _selected.length,
              totalCount: allContacts.length,
              onQueryChanged: (val) => setState(() => _searchQuery = val),
              onClearQuery: () {
                _searchController.clear();
                setState(() => _searchQuery = '');
              },
              onToggleSelectAll: () => _selectAll(allContacts),
            ),
            Flexible(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _NanoContactPickerRecents(
                      selectedContacts: _selected,
                      onContactSelected: _toggleContact,
                    ),
                    _NanoContactPickerApps(
                      payload: widget.payload,
                      hasSelectedContacts: _selected.isNotEmpty,
                      preferredPackage: _preferredPackage,
                      onSelectPackage: (pkg) => setState(() => _preferredPackage = pkg),
                    ),
                    _NanoContactPickerList(
                      searchQuery: _searchQuery,
                      selectedContacts: _selected,
                      onContactSelected: _toggleContact,
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
            if (_selected.isNotEmpty) _buildBottomBar(isDark),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar(bool isDark) {
    final count = _selected.length;
    final label = count == 1 ? 'Enviar a 1 persona' : 'Enviar a $count personas';

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
      decoration: BoxDecoration(
        color: isDark ? Colors.black.withValues(alpha: 0.25) : Colors.white.withValues(alpha: 0.45),
        border: Border(
          top: BorderSide(
            color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06),
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          width: double.infinity,
          height: 46,
          child: ElevatedButton.icon(
            onPressed: _onSend,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF22C55E),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              padding: const EdgeInsets.symmetric(horizontal: 20),
            ),
            icon: const Icon(Icons.send_rounded, size: 18),
            label: Text(
              label,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ),
    );
  }
}
