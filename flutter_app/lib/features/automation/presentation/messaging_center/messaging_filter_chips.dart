import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/nano_liquid_button_surface.dart';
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
  /// Filtros primarios visibles en la barra superior (unifica Personal y Negocio
  /// sin requerir el acordeón duplicado "Cuentas y conexiones").
  static const _primary = [
    MessagingCategoryFilter.all,
    MessagingCategoryFilter.personal,
    MessagingCategoryFilter.business,
    MessagingCategoryFilter.unread,
  ];
  static const _secondary = [
    MessagingCategoryFilter.groups,
    MessagingCategoryFilter.contacts,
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
    final nanoColors = NanoThemeExtension.of(context).colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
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
      // Limpia el filtro heredado de plataforma para evitar cruces invisibles.
      if (ref.read(selectedPlatformFilterProvider) != null) {
        ref.read(selectedPlatformFilterProvider.notifier).state = null;
      }
      ref.read(selectedCategoryTabProvider.notifier).state = tab;
    }

    Widget buildChip({
      required String text,
      required bool active,
      VoidCallback? onTap,
      IconData? leadingIcon,
    }) {
      final content = Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (leadingIcon != null) ...[
              Icon(
                leadingIcon,
                size: 15,
                color: active ? Colors.white : colors.onSurfaceVariant,
              ),
              const SizedBox(width: 4),
            ],
            Text(
              text,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                color: active ? Colors.white : colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
      if (active) {
        return NanoLiquidButtonSurface(
          colors: nanoColors,
          isDark: isDark,
          radius: 20,
          child: onTap == null
              ? content
              : Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: onTap,
                    borderRadius: BorderRadius.circular(20),
                    child: content,
                  ),
                ),
        );
      }
      return Material(
        color: colors.surfaceContainerHighest.withValues(
          alpha: isDark ? 0.55 : 0.72,
        ),
        borderRadius: BorderRadius.circular(20),
        child: onTap == null
            ? content
            : InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(20),
                child: content,
              ),
      );
    }

    final secondaryActive = _secondary.contains(selected);
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final tab in _primary)
          buildChip(
            text: label(tab),
            active: selected == tab,
            onTap: () => select(tab),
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
          child: buildChip(
            text: secondaryActive ? label(selected) : 'Más',
            active: secondaryActive,
            leadingIcon: Icons.expand_more_rounded,
          ),
        ),
      ],
    );
  }
}
