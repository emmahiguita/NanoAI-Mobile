import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/broadcast_contact_lists_provider.dart';
import '../../application/whatsapp_contacts_provider.dart';
import '../../domain/broadcast_contact_list.dart';
import '../../domain/whatsapp_contact.dart';

part 'nano_broadcast_list_editor_contacts.part.dart';
part 'nano_broadcast_list_editor_reorder.part.dart';

/// QUÉ HACE: Hoja modal para crear/editar un grupo y agregar, quitar o mover contactos (< 199 líneas).
Future<BroadcastContactList?> showBroadcastListEditorSheet(
  BuildContext context, {
  BroadcastContactList? existing,
  List<String> initialRecipients = const [],
}) => showModalBottomSheet<BroadcastContactList>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (ctx) => _BroadcastListEditorBody(
    existing: existing,
    initialRecipients: existing?.recipients ?? initialRecipients,
  ),
);

class _BroadcastListEditorBody extends ConsumerStatefulWidget {
  const _BroadcastListEditorBody({this.existing, required this.initialRecipients});
  final BroadcastContactList? existing;
  final List<String> initialRecipients;

  @override
  ConsumerState<_BroadcastListEditorBody> createState() => _BroadcastListEditorBodyState();
}

class _BroadcastListEditorBodyState extends ConsumerState<_BroadcastListEditorBody> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  final _searchController = TextEditingController();
  late final List<String> _selected;
  String _query = '';
  bool _reorderMode = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.existing?.name ?? '');
    _selected = widget.initialRecipients.map((e) => e.trim()).where((e) => e.isNotEmpty).toSet().toList();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _toggle(String name) {
    final clean = name.trim();
    if (clean.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      _selected.contains(clean) ? _selected.remove(clean) : _selected.add(clean);
    });
  }

  Future<void> _requestContactsPermission() async {
    final granted = await ref.read(whatsappContactsServiceProvider).requestPermission();
    if (mounted && granted) {
      ref.invalidate(contactsPermissionProvider);
      ref.invalidate(allWhatsAppContactsProvider);
    }
  }

  Future<void> _pickSingleFromSystem() async {
    final contact = await ref.read(whatsappContactsServiceProvider).pickSingleContact();
    if (!mounted || contact == null) return;
    final target = contact.name.trim().isNotEmpty ? contact.name.trim() : contact.number.trim();
    if (target.isNotEmpty && !_selected.contains(target)) _toggle(target);
  }

  void _reorderMember(int oldIndex, int newIndex) {
    var target = newIndex > oldIndex ? newIndex - 1 : newIndex;
    if (oldIndex < 0 || oldIndex >= _selected.length || target < 0 || target >= _selected.length) return;
    HapticFeedback.selectionClick();
    setState(() => _selected.insert(target, _selected.removeAt(oldIndex)));
  }

  Future<void> _moveToOtherList(String contact, BroadcastContactList target) async {
    final fromId = widget.existing?.id;
    final notifier = ref.read(broadcastContactListsProvider.notifier);
    if (fromId != null) {
      await notifier.moveRecipient(recipient: contact, fromListId: fromId, toListId: target.id);
    } else {
      await notifier.saveList(
        id: target.id,
        name: target.name,
        recipients: <String>{...target.recipients, contact}.toList(),
      );
    }
    if (!mounted) return;
    setState(() => _selected.remove(contact));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$contact movido a "${target.name}".')),
    );
  }

  Future<void> _save() async {
    if (_saving || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      final saved = await ref.read(broadcastContactListsProvider.notifier).saveList(
        id: widget.existing?.id,
        name: _nameController.text.trim(),
        recipients: _selected,
      );
      if (mounted) Navigator.of(context).pop(saved);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasPerm = ref.watch(contactsPermissionProvider).valueOrNull ?? false;
    final contactsAsync = ref.watch(allWhatsAppContactsProvider);
    final allLists = ref.watch(broadcastContactListsProvider);
    final otherLists = allLists.where((l) => l.id != widget.existing?.id).toList();
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final contacts = contactsAsync.valueOrNull ?? const [];
    final seen = <String>{};
    final qLower = _query.toLowerCase();
    final filtered = contacts.where((c) {
      if (!c.isWhatsAppVerified && c.number.isEmpty) return false;
      final key = c.number.isNotEmpty ? c.number : c.name.toLowerCase();
      if (!seen.add(key)) return false;
      if (qLower.isEmpty) return true;
      return c.name.toLowerCase().contains(qLower) || c.number.toLowerCase().contains(qLower);
    }).toList();

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomInset + 16),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.8,
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _BroadcastEditorTopBar(
                isEditing: widget.existing != null,
                saving: _saving,
                selectedCount: _selected.length,
                nameController: _nameController,
                reorderMode: _reorderMode,
                onSave: _save,
                onModeChanged: (v) => setState(() => _reorderMode = v),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: !_reorderMode
                    ? _BroadcastEditorChooseView(
                        contactsAsync: contactsAsync,
                        filtered: filtered,
                        selected: _selected,
                        searchController: _searchController,
                        query: _query,
                        hasPermission: hasPerm,
                        onRequestPermission: _requestContactsPermission,
                        onPickSingleContact: _pickSingleFromSystem,
                        onQueryChanged: (v) => setState(() => _query = v.trim()),
                        onClearQuery: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                        onToggle: _toggle,
                      )
                    : _BroadcastReorderMembersList(
                        selected: _selected,
                        otherLists: otherLists,
                        onReorder: _reorderMember,
                        onRemove: _toggle,
                        onMoveToList: _moveToOtherList,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
