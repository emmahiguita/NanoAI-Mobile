import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/services/nano_runtime_api.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/navigation/nano_nav_constants.dart';
import '../../../../core/widgets/navigation/nano_nav_mode_provider.dart';
import '../../application/whatsapp_contacts_provider.dart';
import 'messaging_ambient_backdrop.dart';
import 'messaging_accounts_section.dart';
import 'messaging_center_banners.dart';
import 'messaging_center_header.dart';
import 'messaging_ios_web_banner.dart';
import 'messaging_error_card.dart';
import 'messaging_center_providers.dart';
import 'messaging_conversations_view.dart';
import 'messaging_filter_chips.dart';
import 'messaging_search_bar.dart';
import 'notification_history_provider.dart';
import 'whatsapp_web_background_host.dart';

/// Reúne las conversaciones y conexiones del Centro de Mensajería.
///
/// La visualización masiva de contactos se desacopla en `ContactsSideSheet`
/// (Material 3 Modal Side Sheet) para preservar el flujo principal limpio.
class MessagingCenterView extends ConsumerStatefulWidget {
  const MessagingCenterView({super.key});

  @override
  ConsumerState<MessagingCenterView> createState() =>
      _MessagingCenterViewState();
}

class _MessagingCenterViewState extends ConsumerState<MessagingCenterView>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Actualiza fuentes locales y permisos al regresar desde Android.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Al volver de segundo plano (resumed), invalidamos la lista para recargar de SQLite.
    if (state == AppLifecycleState.resumed) {
      ref.invalidate(archivedConversationIdsProvider);
      ref.invalidate(removedConversationIdsProvider);
      ref.invalidate(notificationHistoryConversationsProvider);
      ref.invalidate(allHubConversationsProvider);
      if (Platform.isAndroid) ref.invalidate(notificationAccessProvider);
      ref.invalidate(contactsPermissionProvider);
    }
  }

  /// Alinea búsqueda, filtros y conexiones con la cabecera y reserva espacio para el dock.
  @override
  Widget build(BuildContext context) {
    // El acceso a notificaciones de otras apps es una capacidad de Android.
    final accessAsync = Platform.isAndroid
        ? ref.watch(notificationAccessProvider)
        : null;
    final colors = NanoThemeExtension.of(context).colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final navState = ref.watch(nanoNavModeProvider);
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final bottomReserve = navState.isBottomBarMode
        ? (isLandscape ? kNanoBarScrollReserveLandscape : kNanoBarScrollReserve)
        : (MediaQuery.paddingOf(context).bottom + 16.0);

    return Stack(
      children: [
        // La sesión ocupa un único host detrás del panel, sin navegación manual.
        const Positioned.fill(child: WhatsAppWebBackgroundHost()),
        Positioned.fill(
          child: ColoredBox(
            color: isDark ? colors.background : const Color(0xFFF8FAFC),
          ),
        ),
        // El paisaje y su neblina terminan antes de la primera conversación.
        MessagingAmbientBackdrop(isDark: isDark),
        Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    NanoSpacing.md,
                    isLandscape ? 2 : 6,
                    NanoSpacing.md,
                    0,
                  ),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      const MessagingCenterHeader(),
                      const SizedBox(height: 6),
                      const MessagingSearchBar(),
                      const SizedBox(height: 4),
                      const MessagingFilterChips(),
                      const MessagingAccountsSection(),
                      const MessagingIosWebBanner(),
                      accessAsync?.when(
                        data: (status) {
                          if (!status.accessGranted) {
                            return Padding(
                              padding: const EdgeInsets.only(top: 9),
                              child: MessagingPermissionBanner(
                                icon: Icons.notifications_off_rounded,
                                color: const Color(0xFFFF6B35),
                                title: 'Permiso de Notificaciones requerido',
                                subtitle:
                                    'NanoAI necesita acceso para leer y responder mensajes en segundo plano.',
                                actionLabel: 'Conceder permiso',
                                onAction: () async {
                                  await NanoRuntimeApi.instance
                                      .openNotificationAccessSettings();
                                  if (!mounted) return;
                                  ref.invalidate(notificationAccessProvider);
                                },
                              ),
                            );
                          }
                          if (!status.connected) {
                            return Padding(
                              padding: const EdgeInsets.only(top: 9),
                              child: MessagingPermissionBanner(
                                icon: Icons.link_off_rounded,
                                color: const Color(0xFFFFBB00),
                                title: 'Listener desconectado',
                                subtitle:
                                    'El servicio de captura de notificaciones está inactivo.',
                                actionLabel: 'Reconectar',
                                onAction: () async {
                                  await NanoRuntimeApi.instance
                                      .openNotificationAccessSettings();
                                  if (!mounted) return;
                                  ref.invalidate(notificationAccessProvider);
                                },
                              ),
                            );
                          }
                          return const SizedBox.shrink();
                        },
                        loading: () => const SizedBox.shrink(),
                        error: (error, _) => Padding(
                          padding: const EdgeInsets.only(top: 9),
                          child: MessagingErrorCard(
                            error: error,
                            onRetry: () =>
                                ref.invalidate(notificationAccessProvider),
                          ),
                        ),
                      ) ?? const SizedBox.shrink(),
                      const SizedBox(height: 8),
                    ]),
                  ),
                ),
                const MessagingConversationsView(),
                SliverToBoxAdapter(child: SizedBox(height: bottomReserve)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
