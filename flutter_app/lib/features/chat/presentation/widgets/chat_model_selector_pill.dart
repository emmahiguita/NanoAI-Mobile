import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/providers/api_provider_service_provider.dart';
import 'package:nanoai/core/providers/chat_provider.dart';
import 'package:nanoai/core/services/api_provider_service.dart';
import 'package:nanoai/core/services/remote_inference_config.dart';
import 'package:nanoai/core/services/windows_engine_supervisor.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'nano_model_dropdown_menu.dart';

/// Píldora compacta del modelo activo; la selección vive en el dock de escritorio.
///
/// Muestra el nombre legible abreviado cuando el espacio es reducido y el
/// origen verificable (`Local`, `API` u `Offline`), evitando que la barra
/// superior recorte el inicio del texto en pantallas de 320–360 dp.
class ChatModelSelectorPill extends ConsumerWidget {
  const ChatModelSelectorPill({
    super.key,
    this.showPlus = false,
    this.preferBelow = true,
    this.interactive = true,
  });

  final bool showPlus;
  final bool preferBelow;
  /// El dock desktop asume el cambio de modelo; la píldora conserva solo el estado.
  final bool interactive;

  /// Abre el menú en tamaños sin dock y mantiene el modelo visible en escritorio.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
    } else if ((Platform.isWindows || Platform.isLinux || Platform.isMacOS) &&
        WindowsEngineSupervisor.instance.hasEngineBinary) {
      label = 'Elegir modelo';
      originTag = 'Sin modelo';
    } else {
      label = 'Elegir modelo';
      originTag = 'Sin motor';
    }

    final colors = NanoThemeExtension.of(context).colors;
    final onSurface = colors.onSurface;
    final statusColor = (originTag == 'Sin motor' || originTag == 'Sin modelo')
        ? colors.onSurfaceVariant.withValues(alpha: 0.45)
        : (originTag == 'Local' ? colors.success : colors.accent);

    final semanticLabel = interactive
        ? 'Modelo activo: $label ($originTag). Toca para cambiar de modelo'
        : 'Modelo activo: $label ($originTag)';
    return Semantics(
      button: interactive,
      label: semanticLabel,
      child: MouseRegion(
        cursor: interactive
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        child: InkWell(
          canRequestFocus: interactive,
          onTap: interactive
              ? () => NanoModelDropdownMenu.show(
                  context,
                  preferBelow: preferBelow,
                )
              : null,
          borderRadius: BorderRadius.circular(999),
          child: Container(
            constraints: const BoxConstraints(minHeight: 32),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: colors.surfaceVariant.withValues(alpha: 0.48),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: colors.outlineVariant.withValues(alpha: 0.32),
                width: 0.85,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6.5,
                  height: 6.5,
                  decoration: BoxDecoration(
                    color: statusColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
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
                      fontFamily: 'Inter',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.2,
                      color: onSurface.withValues(alpha: 0.94),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: colors.accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    originTag,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color: colors.accent,
                    ),
                  ),
                ),
                if (interactive) ...[
                  const SizedBox(width: 4),
                  Icon(
                    CupertinoIcons.chevron_down,
                    size: 10.5,
                    color: colors.accent,
                  ),
                ],
              ],
            ),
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
