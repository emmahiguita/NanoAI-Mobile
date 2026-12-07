part of 'api_provider_settings_card.dart';

/// Conecta las tres acciones del formulario con sus operaciones reales.
extension _ApiProviderActions on _McpApiProviderSettingsCardState {
  /// Valida el destino antes de leer o enviar una clave guardada.
  ApiProviderConfig _draft({required bool needsModel}) {
    final saved = _config!;
    final config = saved.copyWith(
      model: _model.text.trim(),
      baseUrl: _url.text.trim(),
    );
    if (config.provider == ApiProviderKind.local) return config;
    ApiProviderProbe.validateBase(config);
    if (ApiProviderSettingsStore.splitApiKeys(_key.text).isEmpty &&
        !_sameCredentialDestination(config)) {
      throw const ApiProviderException(
        'Introduce una clave para el nuevo destino.',
      );
    }
    if (needsModel && config.model.isEmpty) {
      throw const ApiProviderException('Selecciona o escribe un modelo API.');
    }
    return config;
  }

  /// Las credenciales de un endpoint compatible pertenecen a su origen.
  bool _sameCredentialDestination(ApiProviderConfig config) {
    if (config.provider != ApiProviderKind.openAiCompatible) return true;
    final previous = Uri.tryParse(_config!.baseUrl);
    final destination = Uri.tryParse(config.baseUrl);
    return previous != null &&
        previous.scheme == 'https' &&
        previous.host.isNotEmpty &&
        destination != null &&
        previous.origin == destination.origin;
  }

  /// Valida o prueba la clave elegida en el borrador.
  Future<String> _probeKey(ApiProviderConfig config) async {
    final entered = ApiProviderSettingsStore.splitApiKeys(_key.text);
    final key =
        entered.firstOrNull ??
        ApiCredentialBadge.resolve(
          await _store.readApiKeys(config.provider),
          _selectedKeyId,
        );
    if (key == null || key.isEmpty) {
      throw const ApiProviderException('Añade una clave para este proveedor.');
    }
    return key;
  }

  /// Único punto que activa el proveedor y conserva su clave en el almacén.
  Future<void> _save() => _run(() async {
    final config = _draft(needsModel: true);
    final entered = ApiProviderSettingsStore.splitApiKeys(_key.text);
    final saved = _sameCredentialDestination(config)
        ? await _store.readApiKeys(config.provider)
        : <String>[];
    if (_replaceSelectedKey && entered.isNotEmpty) {
      final replaced = ApiCredentialBadge.resolve(saved, _selectedKeyId);
      if (replaced != null) saved.remove(replaced);
    }
    final keys = config.provider == ApiProviderKind.local
        ? const <String>[]
        : ApiCredentialBadge.forActivation(
            saved: saved,
            entered: entered,
            selectedId: _selectedKeyId,
          );
    await _store.save(config, apiKey: keys.isEmpty ? null : keys.join('\n'));
    if (!mounted) return null;
    if (config.provider != ApiProviderKind.local) {
      final remote = ref.read(remoteInferenceConfigProvider);
      if (remote.isRemote) {
        await ref.read(remoteInferenceConfigProvider.notifier).updateConfig(
          target: InferenceExecutionTarget.onDevice,
          serverUrl: remote.serverUrl,
          apiKey: remote.apiKey,
          apiModel: remote.apiModel,
        );
      }
    }
    ref.invalidate(apiChatConnectionProvider);
    final activated = config.copyWith(hasApiKey: keys.isNotEmpty);
    _savedKeys = ApiCredentialBadge.describe(keys);
    _activeKeyId = _savedKeys.firstOrNull?.id;
    _selectedKeyId = _activeKeyId;
    _active = activated;
    _config = activated;
    _key.clear();
    _showKey = false;
    _replaceSelectedKey = false;
    return '${config.provider.label} quedó activo.';
  });

  /// Comprueba la credencial del borrador y deja el catálogo en esta pantalla.
  Future<void> _checkCatalog() => _run(() async {
    _catalogVerified = false;
    _models = const [];
    final config = _draft(needsModel: false);
    final key = await _probeKey(config);
    if (!mounted) return null;
    final probe = _probe = ApiProviderProbe();
    try {
      final models = await probe.listModels(config, key);
      if (!mounted) return null;
      _models = models;
      _catalogVerified = config.provider != ApiProviderKind.openAiCompatible;
      final result = config.provider == ApiProviderKind.openAiCompatible
          ? 'Catálogo consultado.'
          : 'Clave aceptada por el proveedor.';
      return '$result ${models.length} modelos en el catálogo recibido.';
    } finally {
      probe.close();
      _probe = null;
    }
  });

  /// Abre una conversación temporal con la clave y el modelo del borrador.
  Future<void> _openTestChat() => _run(() async {
    final config = _draft(needsModel: true);
    final store = _store;
    final key = await _probeKey(config);
    if (!mounted) return null;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ApiProviderTestChat(
          store: store,
          config: config,
          apiKey: key,
          onVerified: () {
            if (mounted) setState(() => _responseVerified = true);
          },
        ),
      ),
    );
    return _responseVerified
        ? 'El modelo respondió en el chat de prueba.'
        : null;
  });

  /// Solo modifica el borrador al elegir un ID recibido del proveedor.
  Future<void> _pickModel() async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        top: false,
        child: ListView.builder(
          itemCount: _models.length,
          itemBuilder: (_, index) {
            final id = _models[index];
            return ListTile(
              title: Text(id),
              selected: id == _model.text,
              onTap: () => Navigator.pop(context, id),
            );
          },
        ),
      ),
    );
    if (!mounted || selected == null) return;
    _model.text = selected;
    _clearResult();
  }
}
