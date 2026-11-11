part of 'api_provider_settings_card.dart';

/// Formulario desplazable, con credenciales, pruebas y activación separadas.
extension _ApiProviderForm on _McpApiProviderSettingsCardState {
  Widget _buildSettings() {
    final theme = Theme.of(context);
    final config = _config;
    return Scaffold(
      appBar: AppBar(
        title: const NanoDrawerHeader(child: Text('Proveedor del agente')),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_active case final active?) _activeStatus(active),
                    const SizedBox(height: 12),
                    InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Proveedor',
                        border: OutlineInputBorder(),
                      ),
                      child: DropdownButton<ApiProviderKind>(
                        value: config?.provider,
                        isExpanded: true,
                        isDense: true,
                        underline: const SizedBox.shrink(),
                        items: [
                          for (final provider in ApiProviderKind.values)
                            DropdownMenuItem(
                              value: provider,
                              child: Text(provider.label),
                            ),
                        ],
                        onChanged: _busy ? null : _selectProvider,
                      ),
                    ),
                    if (config != null) ...[
                      const SizedBox(height: 16),
                      if (config.provider == ApiProviderKind.local)
                        const Text('El chat usa el modelo del dispositivo.')
                      else
                        ..._remoteFields(config),
                    ],
                    if (_busy) ...[
                      const SizedBox(height: 16),
                      const LinearProgressIndicator(),
                    ],
                    if (_feedback case final message?) ...[
                      const SizedBox(height: 12),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          message,
                          style: TextStyle(
                            color: _failed ? theme.colorScheme.error : null,
                          ),
                        ),
                      ),
                    ],
                    if (config != null) ...[
                      const SizedBox(height: 20),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: FilledButton(
                          onPressed: _busy ? null : _save,
                          child: const Text('Guardar y activar'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Distingue la configuración guardada del borrador visible en los campos.
  Widget _activeStatus(ApiProviderConfig active) {
    final scheme = Theme.of(context).colorScheme;
    final ready = active.provider == ApiProviderKind.local || active.hasApiKey;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        ready ? Icons.power_settings_new_rounded : Icons.info_outline,
        color: ready ? scheme.primary : scheme.error,
      ),
      title: Text('Activo en el chat · ${active.provider.label}'),
      subtitle: Text(
        active.provider == ApiProviderKind.local
            ? 'Modelo del dispositivo'
            : ready
            ? active.model
            : '${active.model} · Falta una clave guardada',
      ),
    );
  }

  /// Mantiene visible el destino y la clave enmascarada durante la edición.
  List<Widget> _remoteFields(ApiProviderConfig config) {
    final compatible = config.provider == ApiProviderKind.openAiCompatible;
    return [
      if (compatible) ...[
        TextField(
          controller: _url,
          enabled: !_busy,
          keyboardType: TextInputType.url,
          autocorrect: false,
          onChanged: (_) => _clearResult(clearModels: true),
          decoration: const InputDecoration(
            labelText: 'URL base HTTPS',
            hintText: 'https://api.ejemplo.com/v1',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
      ],
      ..._keyFields(config),
      const SizedBox(height: 12),
      TextField(
        controller: _model,
        enabled: !_busy,
        autocorrect: false,
        onChanged: (_) => _clearResult(),
        decoration: InputDecoration(
          labelText: 'Modelo API',
          hintText: 'ID del modelo',
          border: const OutlineInputBorder(),
          suffixIcon: _models.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Elegir modelo del catálogo',
                  onPressed: _busy ? null : _pickModel,
                  icon: const Icon(Icons.list_alt_outlined),
                ),
        ),
      ),
      const SizedBox(height: 12),
      const Text(
        'Al activar la API, el proveedor recibe el texto necesario para responder en el chat.',
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          OutlinedButton(
            onPressed: _busy ? null : _checkCatalog,
            child: Text(compatible ? 'Consultar modelos' : 'Validar clave'),
          ),
          OutlinedButton.icon(
            onPressed: _busy ? null : _openTestChat,
            icon: const Icon(Icons.chat_bubble_outline_rounded),
            label: const Text('Abrir chat de prueba'),
          ),
        ],
      ),
      if (_catalogVerified || _responseVerified)
        Wrap(
          spacing: 8,
          children: [
            if (_catalogVerified)
              const Chip(
                avatar: Icon(Icons.verified_outlined),
                label: Text('Clave validada'),
              ),
            if (_responseVerified)
              const Chip(
                avatar: Icon(Icons.check_rounded),
                label: Text('Respuesta verificada'),
              ),
          ],
        ),
    ];
  }
}
