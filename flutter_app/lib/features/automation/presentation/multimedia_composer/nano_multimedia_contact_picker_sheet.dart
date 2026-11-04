import 'dart:math' as math;
import 'package:nanoai/core/widgets/nano_search_field.dart';
// nano_multimedia_contact_picker_sheet.dart
//
// QUÉ HACE:
// Panel de selección de destinatarios para MenuAnchor de Material 3 con estética iOS Liquid Glass.
//
// CÓMO FUNCIONA:
// - Despliega un menú flotante anclado mediante MenuAnchor al botón activador de destinatarios.
// - Conecta allWhatsAppContactsProvider con búsqueda reactiva instantánea y selección por lote.
// - Muestra celdas estilo menú iOS con checkmark circular interactivo sin cerrar el menú al marcar.
//
// POR QUÉ:
// Sustituye la sábana inferior (showModalBottomSheet) por un menú flotante anclado según:
// https://pub.dev/documentation/material_ui/latest/material_ui/MenuAnchor-class.html (< 170 líneas).

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/whatsapp_contacts_provider.dart';
import '../../domain/whatsapp_contact.dart';

part 'nano_multimedia_contact_picker_header.part.dart';
part 'nano_multimedia_contact_picker_search.part.dart';
part 'nano_multimedia_contact_picker_list.part.dart';
part 'nano_multimedia_contact_picker_tile.part.dart';

/// Menú flotante anclado estilo iOS con lista filtrable de destinatarios de WhatsApp.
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
      if (_selected.contains(name)) {
        _selected.remove(name);
      } else {
        _selected.add(name);
      }
    });
    widget.onToggle(name);
  }

  void _selectAll(List<WhatsAppContact> contacts) {
    HapticFeedback.mediumImpact();
    final allSelected = contacts.every((c) => _selected.contains(c.name));
    setState(() {
      if (allSelected) {
        for (final c in contacts) {
          _selected.remove(c.name);
        }
      } else {
        for (final c in contacts) {
          _selected.add(c.name);
        }
      }
    });
    widget.onSelectionChanged?.call(_selected.toList());
  }

  void _clearSelection() {
    HapticFeedback.lightImpact();
    setState(() => _selected.clear());
    widget.onSelectionChanged?.call(const []);
  }

  /// Menu compacto y desplazable, acotado por area segura y teclado.
  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentColor = Theme.of(context).colorScheme.primary;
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
              onToggleContact: _toggleContact,
              accentColor: accentColor,
              isDark: isDark,
            ),
          ),
        ],
      ),
    );
  }

  List<WhatsAppContact> _filterContacts(List<WhatsAppContact> list) {
    final seen = <String>{};
    return list.where((c) {
      if (!c.isWhatsAppVerified) return false;
      final key = c.number.isNotEmpty ? c.number : c.name.toLowerCase();
      if (!seen.add(key)) return false;
      if (_filter.isEmpty) return true;
      return c.name.toLowerCase().contains(_filter) ||
          c.number.contains(_filter);
    }).toList();
  }
}

/// Alias retrocompatible para integraciones previas.
typedef RecipientPickerSheet = RecipientPickerMenu;
