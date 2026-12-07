import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/models/catalog_models.dart';
import 'package:nanoai/core/providers/api_provider_service_provider.dart';
import 'package:nanoai/core/providers/chat_provider.dart';
import 'package:nanoai/core/services/api_provider_service.dart';
import 'package:nanoai/core/services/remote_inference_config.dart';
import 'package:nanoai/features/models/application/models_provider.dart';
import 'package:nanoai/features/models/domain/local_model.dart';
import 'package:nanoai/features/terminal/agy_session_helper.dart';
import 'agy_models_discovery.dart';
import '../domain/chat_selectable_model.dart';
import '../../models/data/desktop_model_storage_scanner.dart';

part 'chat_model_activation.part.dart';

/// Proveedor que resuelve los modelos y motores del Chat verificando el
/// almacenamiento local real, las credenciales API guardadas y el entorno CLI.
final chatSelectableModelsProvider =
    FutureProvider.autoDispose<List<ChatSelectableModel>>((ref) async {
      final store = ref.watch(apiProviderSettingsStoreProvider);
      final chatState = ref.watch(chatProvider);
      final modelsState = ref.watch(modelsProvider);
      final repo = ref.watch(localModelRepositoryProvider);

      final catalogList = modelsState.models.isNotEmpty
          ? modelsState.models
          : await repo.listModels();

      final chatNames = {for (final m in NeuralCatalog.chatModels) m.name};
      final chatLocals = catalogList
          .where((m) => chatNames.contains(m.name))
          .toList();

      final result = <ChatSelectableModel>[];

      // 1. MODELOS INSTALADOS EN EL DISPOSITIVO
      for (final local in chatLocals.where(
        (m) => m.downloadState == ModelDownloadState.installed,
      )) {
        final isActive =
            chatState.activeModel == local.name ||
            (local.localPath != null &&
                local.localPath == chatState.activeModelPath);
        result.add(
          ChatSelectableModel(
            id: local.id,
            displayName: local.name,
            subtitle:
                'Motor local ${_backendLabel(local.backendType)} · ${local.params}',
            provider: ApiProviderKind.local,
            origin: ChatModelOrigin.device,
            statusLabel: isActive && chatState.engineOnline
                ? 'Listo'
                : 'Instalado',
            isLocal: true,
            isInstalled: true,
            localPath: local.localPath,
          ),
        );
      }

      final detectedList = modelsState.detected.isNotEmpty
          ? modelsState.detected
          : (Platform.isWindows || Platform.isLinux || Platform.isMacOS
                ? await DesktopModelStorageScanner.scanDesktopModels()
                : const []);
      for (final detected in detectedList.where((d) => d.usable)) {
        final targetPath = detected.path ?? detected.uri;
        if (result.any((m) => m.localPath == targetPath)) continue;
        final isActive = targetPath == chatState.activeModelPath;
        result.add(
          ChatSelectableModel(
            id: detected.uri,
            displayName: detected.name,
            subtitle: 'Almacenamiento local GGUF',
            provider: ApiProviderKind.local,
            origin: ChatModelOrigin.device,
            statusLabel: isActive && chatState.engineOnline
                ? 'Listo'
                : 'Instalado',
            isLocal: true,
            isInstalled: true,
            localPath: targetPath,
          ),
        );
      }

      final activePath = chatState.activeModelPath;
      if (activePath != null &&
          activePath.isNotEmpty &&
          !result.any((m) => m.localPath == activePath) &&
          File(activePath).existsSync()) {
        result.add(
          ChatSelectableModel(
            id: activePath,
            displayName: chatState.activeModel.isNotEmpty
                ? chatState.activeModel
                : 'Modelo local activo',
            subtitle: 'Motor local en dispositivo',
            provider: ApiProviderKind.local,
            origin: ChatModelOrigin.device,
            statusLabel: chatState.engineOnline ? 'Listo' : 'Instalado',
            isLocal: true,
            isInstalled: true,
            localPath: activePath,
          ),
        );
      }

      // 2. PROVEEDORES API
      const apiKinds = [
        ApiProviderKind.gemini,
        ApiProviderKind.openAi,
        ApiProviderKind.anthropic,
        ApiProviderKind.deepSeek,
        ApiProviderKind.groq,
        ApiProviderKind.openRouter,
      ];
      for (final kind in apiKinds) {
        final cfg = await store.loadForProvider(kind);
        final modelId = cfg.model.trim().isNotEmpty
            ? cfg.model.trim()
            : kind.defaultModel;
        result.add(
          ChatSelectableModel(
            id: '${kind.name}:$modelId',
            displayName: '${kind.label} · $modelId',
            subtitle: cfg.hasApiKey
                ? 'Credencial guardada · ${kind.label}'
                : 'Requiere configurar API key',
            provider: kind,
            origin: ChatModelOrigin.api,
            statusLabel: cfg.hasApiKey ? 'Con clave' : 'Sin clave',
            hasApiKey: cfg.hasApiKey,
          ),
        );
      }

      // 3. AGENTES Y CLI (ejecutable directamente desde el Chat)
      final hasCliSession = AgySessionHelper.hasActiveSession('');
      final cliModels = await AgyModelsDiscovery.listAvailableModels();
      if (cliModels.isNotEmpty) {
        for (final cliModel in cliModels) {
          result.add(
            ChatSelectableModel(
              id: 'cli-model:${cliModel.id}',
              displayName: cliModel.label,
              subtitle: 'Antigravity CLI (agy) · Respuesta directa en Chat',
              provider: ApiProviderKind.local,
              origin: ChatModelOrigin.cli,
              statusLabel: 'CLI listo',
              isCli: true,
            ),
          );
        }
      } else {
        result.add(
          ChatSelectableModel(
            id: 'cli-antigravity-agy',
            displayName: 'Antigravity CLI (agy)',
            subtitle: hasCliSession
                ? 'Sesión CLI activa · Responde directo en el Chat'
                : 'Agente CLI en :nanoshell · Seleccionar para usar en Chat',
            provider: ApiProviderKind.local,
            origin: ChatModelOrigin.cli,
            statusLabel: hasCliSession ? 'CLI listo' : 'CLI',
            isCli: true,
          ),
        );
      }

      // 4. CATÁLOGO DISPONIBLE (incluye Needle-3 Sandbox aunque exceda los primeros 3)
      result.addAll(_buildCatalogPreviewModels(chatLocals));

      return result;
    });

String _backendLabel(ModelBackendType type) => switch (type) {
  ModelBackendType.litertlm => 'LiteRT',
  ModelBackendType.mnn => 'MNN',
  ModelBackendType.cactus => 'Cactus',
  ModelBackendType.gguf => 'GGUF',
};
