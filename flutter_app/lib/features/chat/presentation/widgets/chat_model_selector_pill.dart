import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/providers/api_provider_service_provider.dart';
import 'package:nanoai/core/providers/chat_provider.dart';
import 'package:nanoai/core/services/api_provider_service.dart';
import 'package:nanoai/core/services/remote_inference_config.dart';
import 'nano_model_dropdown_menu.dart';

/// Selector compacto del modelo activo para la cabecera del Chat.
///
/// Muestra el nombre legible abreviado cuando el espacio es reducido y el
/// origen verificable (`Local`, `API` u `Offline`), evitando que la barra
/// superior recorte el inicio del texto en pantallas de 320–360 dp.
class ChatModelSelectorPill extends ConsumerWidget {
  const ChatModelSelectorPill({
    super.key,
    this.showPlus = false,
    this.preferBelow = true,
  });

  final bool showPlus;
  final bool preferBelow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final activeConn = ref.watch(apiChatConnectionProvider).valueOrNull;
    final remoteCfg = ref.watch(remoteInferenceConfigProvider);
    final chatState = ref.watch(chatProvider);

    final isCloud =
        !remoteCfg.isRemote &&
        activeConn != null &&
        activeConn.config.provider != ApiProviderKind.local;
    final String label;
    final String originTag;

    if (remoteCfg.usesAntigravityCli) {
      final cliModel = remoteCfg.apiModel.trim();
      label = cliModel.isNotEmpty && cliModel != 'gpt-4o-mini'
          ? _compactModelName(cliModel)
          : 'Antigravity';
      originTag = 'CLI';
    } else if (remoteCfg.isRemote) {
      label = _compactModelName(remoteCfg.targetLabel);
      originTag = remoteCfg.usesRemotePc ? 'PC' : 'API';
    } else if (isCloud) {
      final mName = activeConn.config.model.trim();
      label = mName.isNotEmpty
          ? _compactModelName(mName)
          : activeConn.config.provider.label;
      originTag = 'API';
    } else if (chatState.activeModelPath != null &&
        chatState.activeModel.isNotEmpty) {
      label = _compactModelName(chatState.activeModel);
      originTag = 'Local';
    } else if (chatState.engineOnline) {
      label = 'Elegir modelo';
      originTag = 'Local';
    } else {
      label = 'Elegir modelo';
      originTag = 'Sin motor';
    }

    final onSurface = theme.colorScheme.onSurface;

    return Semantics(
      button: true,
      label: 'Modelo activo: $label ($originTag). Toca para cambiar de modelo',
      child: InkWell(
        onTap: () =>
            NanoModelDropdownMenu.show(context, preferBelow: preferBelow),
        borderRadius: BorderRadius.circular(18),
        child: Container(
          constraints: const BoxConstraints(minHeight: 32),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainer,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: onSurface.withValues(alpha: 0.12),
              width: 0.8,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showPlus) ...[
                Icon(
                  CupertinoIcons.plus,
                  size: 13,
                  color: onSurface.withValues(alpha: 0.75),
                ),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.2,
                    color: onSurface.withValues(alpha: 0.92),
                  ),
                ),
              ),
              const SizedBox(width: 5),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  originTag,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
              const SizedBox(width: 3),
              Icon(
                CupertinoIcons.chevron_down,
                size: 10,
                color: onSurface.withValues(alpha: 0.55),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Abreviación inteligente para la píldora superior sin perder identidad del modelo.
  static String _compactModelName(String raw) {
    return raw
        .replaceAll(RegExp(r'\s*\([^)]*\)'), '')
        .replaceAll('-Instruct', '')
        .replaceAll('-it', '')
        .replaceAll('-', ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}
