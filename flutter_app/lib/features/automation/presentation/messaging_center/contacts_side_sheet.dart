/// CONTACTS-SIDE-SHEET — Hoja lateral Material 3 Expressive para contactos de WhatsApp.
///
/// **QUÉ HACE:**
/// Despliega desde el borde derecho un Modal Side Sheet de Material 3 con el control
/// de alcance de IA, gestión en lote, buscador rápido y listado virtualizado de
/// contactos con separadores limpios y scroll de extensión fija.
library;

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/navigation/nano_nav_constants.dart';
import '../../../../core/widgets/navigation/nano_nav_mode_provider.dart';
import '../../application/whatsapp_contacts_provider.dart';
import 'messaging_contacts_view.dart';
import 'messaging_search_bar.dart';

/// Hoja lateral modal (Material 3 Side Sheet) que aísla la agenda de contactos
/// fuera del flujo principal del Centro de Mensajería.
class ContactsSideSheet extends ConsumerWidget {
  const ContactsSideSheet({super.key});

  /// Abre el Modal Side Sheet deslizándose desde el borde derecho de la pantalla.
  static Future<void> show(BuildContext context) {
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Cerrar contactos',
      barrierColor: Colors.black.withValues(alpha: 0.5),
      transitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (dialogContext, _, _) => const ContactsSideSheet(),
      transitionBuilder: (dialogContext, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(1.0, 0.0),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        );
      },
    );
  }

  /// Construye la geometría M3 Expressive con bordes izquierdos redondeados (28 px),
  /// cabecera fija con buscador y cuerpo desplazable protegido contra el Dock inferior.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final screenSize = MediaQuery.sizeOf(context);
    final viewPadding = MediaQuery.viewPaddingOf(context);
    final viewInsets = MediaQuery.viewInsetsOf(context);
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final sheetWidth = math.min(screenSize.width * 0.88, 400.0);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final nanoColors = NanoThemeExtension.of(context).colors;
    final isDark = theme.brightness == Brightness.dark;
    final totalContacts =
        ref.watch(allWhatsAppContactsProvider).valueOrNull?.length ?? 0;
    final navState = ref.watch(nanoNavModeProvider);
    final dockReserve = navState.isBottomBarMode
        ? (isLandscape ? kNanoBarScrollReserveLandscape : kNanoBarScrollReserve)
        : 24.0;
    final bottomScrollPadding =
        viewPadding.bottom + viewInsets.bottom + dockReserve;
    const sheetRadius = BorderRadius.horizontal(left: Radius.circular(28));

    return Align(
      alignment: Alignment.centerRight,
      child: GestureDetector(
        onHorizontalDragEnd: (details) {
          if ((details.primaryVelocity ?? 0) > 280) {
            Navigator.of(context).maybePop();
          }
        },
        child: SizedBox(
          width: sheetWidth,
          height: screenSize.height,
          child: Material(
            color: isDark
                ? nanoColors.surface
                : colorScheme.surfaceContainerLow,
            elevation: 8,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: sheetRadius,
              side: BorderSide(
                color: colorScheme.outlineVariant.withValues(alpha: 0.3),
              ),
            ),
            child: SafeArea(
              left: false,
              bottom: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _ContactsSideSheetHeader(totalContacts: totalContacts),
                  Expanded(
                    child: RepaintBoundary(
                      child: CustomScrollView(
                        cacheExtent: 600,
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        slivers: [
                          const SliverPadding(
                            padding: EdgeInsets.fromLTRB(14, 10, 14, 0),
                            sliver: MessagingContactsView(),
                          ),
                          SliverToBoxAdapter(
                            child: SizedBox(height: bottomScrollPadding),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Cabecera limpia del Side Sheet con título tipográfico, contador, cierre y buscador.
class _ContactsSideSheetHeader extends StatelessWidget {
  const _ContactsSideSheetHeader({required this.totalContacts});

  final int totalContacts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dividerColor = colors.outlineVariant.withValues(alpha: 0.22);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: dividerColor)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  'Contactos',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
                if (totalContacts > 0) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '$totalContacts',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                IconButton(
                  tooltip: 'Cerrar',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: Icon(
                    Icons.close_rounded,
                    size: 20,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const MessagingSearchBar(hintText: 'Buscar contacto o número'),
          ],
        ),
      ),
    );
  }
}
