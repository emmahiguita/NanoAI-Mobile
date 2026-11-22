import 'dart:math' as math;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/widgets/nano_search_field.dart';

import '../../application/whatsapp_contacts_provider.dart';
import '../../domain/whatsapp_contact.dart';

part 'nano_multimedia_contact_picker_header.part.dart';
part 'nano_multimedia_contact_picker_search.part.dart';
part 'nano_multimedia_contact_picker_list.part.dart';
part 'nano_multimedia_contact_picker_tile.part.dart';

/// QUÉ HACE:
/// Menú flotante anclado estilo iOS con lista filtrable de destinatarios de WhatsApp.
///
/// CÓMO FUNCIONA:
/// - Despliega un menú emergente vinculado al activador de destinatarios.
/// - Conecta [allWhatsAppContactsProvider] con búsqueda instantánea y selección por lote.
/// - Si no hay permiso READ_CONTACTS, ofrece solicitarlo o seleccionar vía ACTION_PICK.
///
/// POR QUÉ:
/// - Permite seleccionar múltiples destinatarios para difusión de forma visual y accesible (< 200 líneas).
class RecipientPickerMenu extends ConsumerStatefulWidget {
  const RecipientPickerMenu({
    super.key,
    required this.selected,
    required this.onToggle,
    this.onSelectionChanged,
    this.onClose,
  });

  final List<String> selected;
  final ValueChanged<String> onToggle;
  final ValueChanged<List<String>>? onSelectionChanged;
  final VoidCallback? onClose;

  @override
  ConsumerState<RecipientPickerMenu> createState() =>
      _RecipientPickerMenuState();
}

class _RecipientPickerMenuState extends ConsumerState<RecipientPickerMenu> {
  final _searchController = TextEditingController();
  Set<String> _selected = <String>{};
  String _filter = '';

  @override
  void initState() {
    super.initState();
    _selected = widget.selected.toSet();
  }

  @override
  void didUpdateWidget(RecipientPickerMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) {
      _selected = widget.selected.toSet();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _toggleContact(String name) {
    setState(() {
      _selected.contains(name) ? _selected.remove(name) : _selected.add(name);
    });
    widget.onToggle(name);
  }

  void _selectAll(List<WhatsAppContact> contacts) {
    HapticFeedback.mediumImpact();
    final all = contacts.every((c) => _selected.contains(c.name));
    setState(() {
      for (final c in contacts) {
        all ? _selected.remove(c.name) : _selected.add(c.name);
      }
    });
    widget.onSelectionChanged?.call(_selected.toList());
  }

  void _clearSelection() {
    HapticFeedback.lightImpact();
    setState(() => _selected.clear());
    widget.onSelectionChanged?.call(const []);
  }

  Future<void> _requestContacts() async {
    final granted = await ref
        .read(whatsappContactsServiceProvider)
        .requestPermission();
    if (mounted && granted) {
      ref.invalidate(contactsPermissionProvider);
      ref.invalidate(allWhatsAppContactsProvider);
    }
  }

  Future<void> _pickSingle() async {
    final contact = await ref
        .read(whatsappContactsServiceProvider)
        .pickSingleContact();
    if (!mounted || contact == null) return;
    final target = contact.name.trim().isNotEmpty
        ? contact.name.trim()
        : contact.number.trim();
    if (target.isNotEmpty) _toggleContact(target);
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentColor = Theme.of(context).colorScheme.primary;
    final hasPerm = ref.watch(contactsPermissionProvider).valueOrNull ?? false;
    final contactsAsync = ref.watch(allWhatsAppContactsProvider);
    final filtered = contactsAsync.maybeWhen(
      data: _filterContacts,
      orElse: () => const <WhatsAppContact>[],
    );
    final height = math.min(
      320.0,
      math.max(
        0.0,
        media.size.height -
            media.padding.vertical -
            media.viewInsets.bottom -
            32,
      ),
    );
    return SizedBox(
      width: 280,
      height: height,
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: _RecipientPickerHeader(
              searchController: _searchController,
              filter: _filter,
              selectedCount: _selected.length,
              totalFiltered: filtered.length,
              allSelected:
                  filtered.isNotEmpty &&
                  filtered.every((c) => _selected.contains(c.name)),
              onFilterChanged: (value) =>
                  setState(() => _filter = value.trim().toLowerCase()),
              onClearFilter: () {
                _searchController.clear();
                setState(() => _filter = '');
              },
              onSelectAll: () => _selectAll(filtered),
              onClearSelection: _clearSelection,
              onDone: () => widget.onClose?.call(),
              accentColor: accentColor,
              isDark: isDark,
            ),
          ),
          SliverFillRemaining(
            child: _RecipientPickerList(
              contactsAsync: contactsAsync,
              filteredContacts: filtered,
              selectedNames: _selected,
              rawQuery: _searchController.text.trim(),
              onToggleContact: _toggleContact,
              accentColor: accentColor,
              isDark: isDark,
              hasPermission: hasPerm,
              onRequestPermission: _requestContacts,
              onPickSingleContact: _pickSingle,
            ),
          ),
        ],
      ),
    );
  }

  List<WhatsAppContact> _filterContacts(List<WhatsAppContact> list) {
    final seen = <String>{};
    return list.where((c) {
      if (!c.isWhatsAppVerified && c.number.isEmpty) return false;
      final key = c.number.isNotEmpty ? c.number : c.name.toLowerCase();
      if (!seen.add(key)) return false;
      if (_filter.isEmpty) return true;
      return c.name.toLowerCase().contains(_filter) ||
          c.number.contains(_filter);
    }).toList();
  }
}

typedef RecipientPickerSheet = RecipientPickerMenu;
