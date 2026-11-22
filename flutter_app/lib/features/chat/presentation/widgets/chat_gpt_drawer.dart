import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nanoai/core/models/chat_models.dart';
import 'package:nanoai/core/providers/api_provider_service_provider.dart';
import 'package:nanoai/core/providers/chat_provider.dart';
import 'package:nanoai/core/services/api_provider_service.dart';
import 'package:nanoai/core/services/chat_history_store.dart';
import 'package:nanoai/core/services/remote_inference_config.dart';
import 'package:nanoai/core/widgets/nano_components.dart';
import 'package:nanoai/features/automation/presentation/widgets/mcp/api_provider_settings_card.dart';

import 'chat_execution_trace_sheet.dart';

part 'chat_gpt_drawer_history.part.dart';
part 'chat_gpt_drawer_footer.part.dart';

/// Drawer lateral propio del módulo Chat estilo ChatGPT.
///
/// Centraliza buscador, nuevo chat, historial archivado y restauración,
/// opciones propias de la conversación (lectura, exportación, trazas DAG,
/// limpieza) y configuración de modelos/APIs sin depender de menús externos.
class ChatGptDrawer extends ConsumerStatefulWidget {
  const ChatGptDrawer({
    super.key,
    required this.onNewChat,
    required this.onRestoreConversation,
    required this.onOpenReadingMode,
    required this.onExportPdf,
    required this.onExportMarkdown,
    required this.onClearChat,
  });

  final VoidCallback onNewChat;
  final ValueChanged<List<ChatMessage>> onRestoreConversation;
  final VoidCallback onOpenReadingMode;
  final VoidCallback onExportPdf;
  final VoidCallback onExportMarkdown;
  final VoidCallback onClearChat;

  @override
  ConsumerState<ChatGptDrawer> createState() => _ChatGptDrawerState();
}

class _ChatGptDrawerState extends ConsumerState<ChatGptDrawer> {
  final _searchController = TextEditingController();
  late Future<List<Map<String, dynamic>>> _historyFuture;
  String _query = '';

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

    return Drawer(
      width: 300,
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 4,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(24)),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildSearchHeader(context, scheme, state.generating),
            Divider(
              height: 1,
              color: scheme.onSurface.withValues(alpha: 0.08),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  ..._buildDrawerOptions(
                    context,
                    scheme,
                    state,
                    activeConn?.config.provider,
                    hasMessages,
                  ),
                  Divider(
                    height: 16,
                    indent: 14,
                    endIndent: 14,
                    color: scheme.onSurface.withValues(alpha: 0.08),
                  ),
                  if (hasMessages)
                    _buildCurrentChatTile(context, state.messages, scheme),
                  _buildSavedHistoryList(
                    context,
                    scheme,
                    currentMessages: state.messages,
                  ),
                ],
              ),
            ),
            Divider(
              height: 1,
              color: scheme.onSurface.withValues(alpha: 0.08),
            ),
            _buildFooter(context, scheme, engineLabel),
          ],
        ),
      ),
    );
  }
}
