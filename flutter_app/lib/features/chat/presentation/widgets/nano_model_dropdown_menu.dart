import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nanoai/core/providers/api_provider_service_provider.dart';
import 'package:nanoai/core/providers/chat_provider.dart';
import 'package:nanoai/core/services/api_provider_service.dart';
import 'package:nanoai/core/services/remote_inference_config.dart';
import 'package:nanoai/core/widgets/nano_anchored_popover.dart';
import 'package:nanoai/core/widgets/nano_glass_window.dart';
import 'package:nanoai/features/automation/presentation/widgets/mcp/api_provider_settings_card.dart';
import 'package:nanoai/features/models/presentation/widgets/nano_needle_sandbox_sheet.dart';
import 'package:nanoai/features/models/presentation/widgets/remote_inference_dialog.dart';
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
    final size = MediaQuery.sizeOf(anchorContext);
    final isWide = size.width >= 900;
    return showNanoAnchoredPopover<void>(
      anchorContext: anchorContext,
      label: 'Seleccionar modelo',
      maxWidth: isWide ? 404 : 332,
      maxHeight: size.height >= 700 ? 540 : 470,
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

    final compact = MediaQuery.sizeOf(context).height < 480;
    final wide = MediaQuery.sizeOf(context).width >= 900;

    // Usa ConstrainedBox + Flexible en lugar de alturas/anchos rígidos para que
    // en modo horizontal (o con teclado) la lista se adapte sin franjas amarillas.
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: wide ? 392 : 320),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(12, compact ? 6 : 10, 12, compact ? 4 : 6),
            child: Text(
              'Seleccionar modelo',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: onSurface,
              ),
            ),
          ),
          _buildOriginFilterRow(),
          const SizedBox(height: 4),
          Flexible(
            fit: FlexFit.loose,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: compact ? 220 : 300),
              child: modelsAsync.when(
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(child: CircularProgressIndicator.adaptive()),
                ),
                error: (err, _) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Text(
                    'No se pudieron cargar los modelos: $err',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.error,
                    ),
                  ),
                ),
                data: (models) => AnimatedSwitcher(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 150),
                  child: KeyedSubtree(
                    key: ValueKey(_filter),
                    child: _buildGroupedList(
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
              ),
            ),
          ),
          Divider(height: 1, color: onSurface.withValues(alpha: 0.08)),
          _buildManageProvidersFooter(
            context,
            theme,
            activeConn?.config.provider,
            compact: compact,
          ),
        ],
      ),
    );
  }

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
