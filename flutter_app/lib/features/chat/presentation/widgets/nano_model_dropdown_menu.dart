import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nanoai/core/providers/api_provider_service_provider.dart';
import 'package:nanoai/core/providers/chat_provider.dart';
import 'package:nanoai/core/services/api_provider_service.dart';
import 'package:nanoai/core/services/remote_inference_config.dart';
import 'package:nanoai/core/widgets/nano_anchored_popover.dart';
import 'package:nanoai/features/automation/presentation/widgets/mcp/api_provider_settings_card.dart';
import 'package:nanoai/features/models/presentation/widgets/nano_needle_sandbox_sheet.dart';
import '../../application/chat_model_selector_service.dart';
import '../../domain/chat_selectable_model.dart';
import 'nano_model_list_tile.dart';

part 'nano_model_dropdown_sections.part.dart';

/// Selector multimodelo del Chat agrupado por origen real:
/// Dispositivo, Proveedores API, Agentes/CLI y Catálogo.
class NanoModelDropdownMenu extends ConsumerStatefulWidget {
  const NanoModelDropdownMenu({super.key});

  static Future<void> show(
    BuildContext anchorContext, {
    bool preferBelow = true,
  }) {
    return showNanoAnchoredPopover<void>(
      anchorContext: anchorContext,
      label: 'Seleccionar modelo',
      maxWidth: 332,
      maxHeight: 470,
      preferBelow: preferBelow,
      builder: (_) => const NanoModelDropdownMenu(),
    );
  }

  @override
  ConsumerState<NanoModelDropdownMenu> createState() =>
      _NanoModelDropdownMenuState();
}

class _NanoModelDropdownMenuState extends ConsumerState<NanoModelDropdownMenu> {
  ChatModelOrigin? _filter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    final activeConn = ref.watch(apiChatConnectionProvider).valueOrNull;
    final remoteCfg = ref.watch(remoteInferenceConfigProvider);
    final chatState = ref.watch(chatProvider);
    final modelsAsync = ref.watch(chatSelectableModelsProvider);
    final isLocalOnly =
        !remoteCfg.isRemote &&
        (activeConn == null ||
            activeConn.config.provider == ApiProviderKind.local);

    return SizedBox(
      width: 320,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: Text(
              'Seleccionar modelo',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: onSurface,
              ),
            ),
          ),
          _buildOriginFilterRow(),
          const SizedBox(height: 4),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 320),
            child: modelsAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator.adaptive()),
              ),
              error: (err, _) => Padding(
                padding: const EdgeInsets.all(12),
                child: Text('Error: $err', style: const TextStyle(fontSize: 12)),
              ),
              data: (models) => _buildGroupedList(
                context,
                models,
                isLocalOnly: isLocalOnly,
                isCliActive: remoteCfg.usesAntigravityCli,
                activeCliModel: remoteCfg.apiModel.trim(),
                activeModelName: chatState.activeModel,
                activeProvider: activeConn?.config.provider,
              ),
            ),
          ),
          Divider(height: 1, color: onSurface.withValues(alpha: 0.08)),
          _buildManageProvidersFooter(
            context,
            theme,
            activeConn?.config.provider,
          ),
        ],
      ),
    );
  }

  Widget _buildManageProvidersFooter(
    BuildContext context,
    ThemeData theme,
    ApiProviderKind? currentProvider,
  ) => InkWell(
    borderRadius: const BorderRadius.vertical(bottom: Radius.circular(12)),
    onTap: () {
      Navigator.of(context).pop();
      Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) =>
              McpApiProviderSettingsCard(initialProvider: currentProvider),
        ),
      );
    },
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Icon(
            CupertinoIcons.slider_horizontal_3,
            size: 15,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Gestionar proveedores y modelos',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ),
          const Icon(CupertinoIcons.chevron_right, size: 13),
        ],
      ),
    ),
  );

  /// Ejecuta la selección del modelo: abre el Sandbox de Needle, navega al catálogo o activa el backend.
  Future<void> _handleSelection(
    BuildContext context,
    ChatSelectableModel model,
  ) async {
    if (model.routeTarget == 'needle-sandbox') {
      final hostContext = Navigator.of(context).context;
      Navigator.of(context).pop();
      await NanoNeedleSandboxSheet.show(hostContext);
      return;
    }
    if (model.routeTarget != null) {
      Navigator.of(context).pop();
      context.go(model.routeTarget!);
      return;
    }
    await activateChatModel(model, ref);
    if (context.mounted) Navigator.of(context).pop();
  }
}
