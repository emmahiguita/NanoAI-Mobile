part of 'chat_model_selector_service.dart';

/// Activa un modelo local instalado, un proveedor API o Antigravity CLI
/// directamente desde el Chat, sin redirigir a pantallas de ajustes o terminal.
Future<void> activateChatModel(
  ChatSelectableModel model,
  WidgetRef ref,
) async {
  final store = ref.read(apiProviderSettingsStoreProvider);
  final remoteNotifier = ref.read(remoteInferenceConfigProvider.notifier);
  final currentRemote = ref.read(remoteInferenceConfigProvider);

  Future<void> setTarget(InferenceExecutionTarget target, {String? apiModel}) =>
      remoteNotifier.updateConfig(
        target: target,
        serverUrl: currentRemote.serverUrl,
        apiKey: currentRemote.apiKey,
        apiModel: apiModel ?? currentRemote.apiModel,
      );

  if (model.isCli) {
    await store.save(
      const ApiProviderConfig(
        provider: ApiProviderKind.local,
        model: '',
        baseUrl: '',
        hasApiKey: true,
      ),
    );
    final cliModel = model.id.startsWith('cli-model:')
        ? model.id.substring('cli-model:'.length)
        : '';
    await setTarget(InferenceExecutionTarget.antigravityCli, apiModel: cliModel);
  } else if (model.isLocal && model.isInstalled) {
    await setTarget(InferenceExecutionTarget.onDevice);
    await store.save(
      const ApiProviderConfig(
        provider: ApiProviderKind.local,
        model: '',
        baseUrl: '',
        hasApiKey: true,
      ),
    );
    ref
        .read(chatProvider.notifier)
        .selectModel(model.displayName, path: model.localPath);
  } else if (!model.isLocal && !model.isCli) {
    await setTarget(InferenceExecutionTarget.onDevice);
    final cfg = await store.loadForProvider(model.provider);
    final resolvedModel = cfg.model.trim().isNotEmpty
        ? cfg.model.trim()
        : model.provider.defaultModel;
    await store.save(
      cfg.copyWith(
        provider: model.provider,
        model: resolvedModel,
        baseUrl: cfg.baseUrl.isNotEmpty
            ? cfg.baseUrl
            : model.provider.defaultBaseUrl,
      ),
    );
  }
  ref.invalidate(apiChatConnectionProvider);
}

/// Construye la vista previa de modelos no instalados para el selector del Chat,
/// asegurando la visibilidad de `Needle-3` aunque exceda los 3 primeros.
List<ChatSelectableModel> _buildCatalogPreviewModels(
  List<LocalModel> chatLocals,
) {
  final uninstalled = chatLocals
      .where((m) => m.downloadState != ModelDownloadState.installed)
      .toList();
  final preview = uninstalled.take(3).toList();
  for (final needle in uninstalled.where(
    (m) => m.name.toLowerCase().contains('needle'),
  )) {
    if (!preview.any((m) => m.id == needle.id)) preview.add(needle);
  }
  return [
    for (final item in preview)
      ChatSelectableModel(
        id: 'catalog:${item.id}',
        displayName: item.name,
        subtitle:
            '${_backendLabel(item.backendType)} · ${item.sizeGb.toStringAsFixed(1)} GB · No instalado',
        provider: ApiProviderKind.local,
        origin: ChatModelOrigin.catalog,
        statusLabel: 'Descargar',
        isLocal: true,
        isInstalled: false,
        routeTarget: '/models',
      ),
  ];
}
