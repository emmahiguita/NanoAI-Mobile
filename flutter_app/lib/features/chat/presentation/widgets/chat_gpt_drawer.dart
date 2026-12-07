import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/models/chat_models.dart';
import 'package:nanoai/core/providers/api_provider_service_provider.dart';
import 'package:nanoai/core/providers/chat_provider.dart';
import 'package:nanoai/core/providers/settings_provider.dart';
import 'package:nanoai/core/router/app_router.dart';
import 'package:nanoai/core/services/api_provider_service.dart';
import 'package:nanoai/core/services/chat_history_store.dart';
import 'package:nanoai/core/services/remote_inference_config.dart';
import 'package:nanoai/core/widgets/nano_components.dart';
import 'package:nanoai/core/widgets/navigation/nano_destination.dart';
import 'package:nanoai/core/widgets/navigation/nano_drawer_layout.dart';
import 'package:nanoai/core/widgets/navigation/nano_drawer_router.dart';
import 'package:nanoai/core/widgets/navigation/nano_nav_drawer_content.dart';
import 'package:nanoai/core/widgets/navigation/nano_nav_floating_window_header.dart';
import 'package:nanoai/core/widgets/navigation/nano_nav_mode_provider.dart';
import 'package:nanoai/features/automation/presentation/widgets/mcp/api_provider_settings_card.dart';

import 'chat_execution_trace_sheet.dart';

part 'chat_gpt_drawer_history.part.dart';
part 'chat_gpt_drawer_footer.part.dart';
part 'chat_gpt_drawer_chat_info_tab.part.dart';
part 'chat_gpt_drawer_tools.part.dart';

/// QUÉ HACE: Panel contextual unificado y vertical del módulo Chat dentro del drawer de Nano.
/// CÓMO FUNCIONA: Apila verticalmente estado del módulo, chats, acciones/APIs y menú Nano.
/// POR QUÉ EXISTE: Reemplaza pestañas horizontales estrechas por lectura vertical profesional.
class ChatGptDrawer extends ConsumerStatefulWidget {
  const ChatGptDrawer({
    super.key,
    required this.onCloseDrawer,
    required this.onRestoreConversation,
    required this.onOpenReadingMode,
    required this.onExportPdf,
    required this.onExportMarkdown,
    required this.onClearChat,
    this.onNewChat,
    this.showModelOptions = true,
  });

  final VoidCallback onCloseDrawer;
  final ValueChanged<List<ChatMessage>> onRestoreConversation;
  final VoidCallback onOpenReadingMode;
  final VoidCallback onExportPdf;
  final VoidCallback onExportMarkdown;
  final VoidCallback onClearChat;
  final VoidCallback? onNewChat;
  final bool showModelOptions;

  @override
  ConsumerState<ChatGptDrawer> createState() => _ChatGptDrawerState();
}

class _ChatGptDrawerState extends ConsumerState<ChatGptDrawer> {
  final _searchController = TextEditingController();
  late Future<List<Map<String, dynamic>>> _historyFuture;
  String _query = '';
  bool _infoExpanded = false;
  bool _chatsExpanded = false;
  bool _toolsExpanded = false;

  @override
  void initState() {
    super.initState();
    _historyFuture = ChatHistoryStore().restoreArchive();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Evita repetir selector y gestión de proveedores cuando el dock ya los contiene.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final state = ref.watch(chatProvider);
    final remoteCfg = ref.watch(remoteInferenceConfigProvider);
    final activeConn = ref.watch(apiChatConnectionProvider).valueOrNull;
    final hasMessages = state.messages.isNotEmpty;

    final cliModel = remoteCfg.apiModel.trim();
    final engineLabel = remoteCfg.usesAntigravityCli
        ? (cliModel.isNotEmpty && cliModel != 'gpt-4o-mini'
              ? 'Antigravity CLI · $cliModel'
              : 'Antigravity CLI')
        : activeConn != null &&
              activeConn.config.provider != ApiProviderKind.local
        ? '${activeConn.config.provider.label} · API'
        : (state.activeModel.isNotEmpty ? state.activeModel : 'Motor local');

    final viewportWidth = MediaQuery.sizeOf(context).width;
    final isDesktopViewport = viewportWidth >= 1080;
    final canNewChat =
        hasMessages && !state.generating && widget.onNewChat != null;

    // Fondo limpio con tinte sutil para lectura nítida y separadores sin cajas pesadas.
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow.withValues(alpha: 0.78),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final showFooter = constraints.maxHeight >= 220;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              NanoNavFloatingWindowHeader(
                onClose: widget.onCloseDrawer,
                onRestoreBar: () {
                  widget.onCloseDrawer();
                  ref.read(nanoNavModeProvider.notifier).convertToBottomBar();
                },
                onSideChange: (right) => ref
                    .read(nanoNavModeProvider.notifier)
                    .setDrawerSide(onRight: right),
              ),
              Divider(height: 1, color: scheme.onSurface.withValues(alpha: 0.08)),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.only(top: 4, bottom: 10),
                  children: [
                    _buildModuleInfoSection(
                      scheme,
                      state,
                      activeConn?.config.provider,
                      engineLabel,
                    ),
                    _sectionDivider(scheme),
                    _buildChatsSection(
                      context,
                      scheme,
                      state.messages,
                      canNewChat: canNewChat,
                    ),
                    _sectionDivider(scheme),
                    _buildChatToolsSection(
                      context,
                      scheme,
                      state,
                      activeConn?.config.provider,
                      hasMessages,
                      isDesktopViewport,
                    ),
                    _sectionDivider(scheme),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        NanoDrawerLayout.indicatorInset + NanoDrawerLayout.rowInset,
                        8,
                        NanoDrawerLayout.indicatorInset,
                        4,
                      ),
                      child: Text(
                        'MENÚ NANO',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.7,
                          color: scheme.onSurface.withValues(alpha: 0.48),
                        ),
                      ),
                    ),
                    NanoNavDrawerContent(
                      selected: null,
                      location: '/chat',
                      onDestinationSelected: (dest) {
                        widget.onCloseDrawer();
                        navigateFromNanoDrawer(dest);
                      },
                      onCloseMenu: widget.onCloseDrawer,
                    ),
                  ],
                ),
              ),
              if (showFooter) ...[
                Divider(
                  height: 1,
                  color: scheme.onSurface.withValues(alpha: 0.08),
                ),
                _buildFooter(context, scheme),
              ],
            ],
          );
        },
      ),
    );
  }
}
