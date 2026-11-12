import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/whatsapp_contacts_provider.dart';
import '../../domain/messaging_platform.dart';
import 'contacts_side_sheet.dart';
import 'messaging_center_providers.dart';

/// Filtros principales completos y opciones secundarias en Más, sin altura fija.
///
/// Al pulsar el filtro «Contactos», despliega [ContactsSideSheet] (Material 3
/// Modal Side Sheet) desde el borde derecho sin inflar la lista principal.
class MessagingFilterChips extends ConsumerWidget {
  const MessagingFilterChips({super.key});
  static const _primary = [
    MessagingCategoryFilter.all,
    MessagingCategoryFilter.unread,
    MessagingCategoryFilter.groups,
  ];
  static const _secondary = [
    MessagingCategoryFilter.contacts,
    MessagingCategoryFilter.personal,
    MessagingCategoryFilter.business,
    MessagingCategoryFilter.archived,
  ];

  /// Muestra los conteos disponibles sin impedir el acceso a la hoja de contactos.
  /// Ajusta los filtros al ancho disponible y abre [ContactsSideSheet] para contactos.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(selectedCategoryTabProvider);
    final unread = ref.watch(pendingRepliesCountProvider);
    final archived =
        ref.watch(categoryCountsProvider)[MessagingCategoryFilter.archived] ??
        0;
    final contacts =
        ref.watch(allWhatsAppContactsProvider).valueOrNull?.length ?? 0;
    final colors = Theme.of(context).colorScheme;
    String label(MessagingCategoryFilter tab) {
      final count = switch (tab) {
        MessagingCategoryFilter.unread => unread,
        MessagingCategoryFilter.contacts => contacts,
        MessagingCategoryFilter.archived => archived,
        _ => 0,
      };
      return count > 0 ? '${tab.label} ($count)' : tab.label;
    }

    void select(MessagingCategoryFilter tab) {
      HapticFeedback.selectionClick();
      if (tab == MessagingCategoryFilter.contacts) {
        if (selected == MessagingCategoryFilter.contacts) {
          ref.read(selectedCategoryTabProvider.notifier).state =
              MessagingCategoryFilter.all;
        }
        ContactsSideSheet.show(context);
        return;
      }
      ref.read(selectedCategoryTabProvider.notifier).state = tab;
    }

    return Wrap(
      spacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final tab in _primary)
          ChoiceChip(
            label: Text(label(tab)),
            selected: selected == tab,
            showCheckmark: false,
            side: BorderSide.none,
            visualDensity: VisualDensity.compact,
            labelStyle: TextStyle(
              fontSize: 11,
              color: selected == tab
                  ? colors.onSecondaryContainer
                  : colors.onSurfaceVariant,
            ),
            selectedColor: colors.secondaryContainer,
            onSelected: (_) => select(tab),
          ),
        PopupMenuButton<MessagingCategoryFilter>(
          tooltip: 'Más filtros',
          onSelected: select,
          itemBuilder: (_) => [
            for (final tab in _secondary)
              CheckedPopupMenuItem(
                value: tab,
                checked: selected == tab,
                child: Text(label(tab)),
              ),
          ],
          child: Chip(
            side: BorderSide.none,
            visualDensity: VisualDensity.compact,
            backgroundColor: _secondary.contains(selected)
                ? colors.secondaryContainer
                : null,
            label: Text(
              _secondary.contains(selected) ? label(selected) : 'Más',
              style: TextStyle(
                fontSize: 11,
                color: _secondary.contains(selected)
                    ? colors.onSecondaryContainer
                    : colors.onSurfaceVariant,
              ),
            ),
            avatar: Icon(
              Icons.expand_more_rounded,
              size: 16,
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
