part of 'api_provider_settings_card.dart';

/// Gestiona la clave elegida y la retirada del conjunto de un proveedor.
extension _ApiProviderKeyActions on _McpApiProviderSettingsCardState {
  /// Escoge una clave existente para la prueba y el siguiente guardado.
  void _selectSavedKey(ApiCredentialBadge credential) {
    setState(() {
      _selectedKeyId = credential.id;
      _replaceSelectedKey = false;
      _key.clear();
    });
    _clearResult(clearModels: true);
  }

  /// Cambia el propósito del campo entre añadir y reemplazar la clave elegida.
  void _editSelectedKey({required bool replace}) {
    setState(() => _replaceSelectedKey = replace);
    _keyFocus.requestFocus();
  }

  /// Muestra qué clave está guardada como activa y cuál se prueba en el borrador.
  List<Widget> _savedKeyTiles(ApiProviderConfig config) => [
    for (final credential in _savedKeys)
      ListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        selected: _selectedKeyId == credential.id && _key.text.trim().isEmpty,
        leading: Icon(
          _selectedKeyId == credential.id && _key.text.trim().isEmpty
              ? Icons.radio_button_checked
              : Icons.radio_button_unchecked,
        ),
        title: Text(credential.label),
        subtitle: Text(
          _active?.provider == config.provider && _activeKeyId == credential.id
              ? 'En uso en el chat'
              : 'Guardada',
        ),
        onTap: _busy ? null : () => _selectSavedKey(credential),
      ),
  ];

  /// Pide confirmación antes de retirar el conjunto de este proveedor.
  Future<void> _clearKey() async {
    final config = _config!;
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Quitar claves guardadas'),
        content: Text(
          'Se quitarán todas las claves de ${config.provider.label} de este dispositivo.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Quitar'),
          ),
        ],
      ),
    );
    if (!mounted || approved != true || config != _config) return;
    await _run(() async {
      await _store.deleteApiKey(config.provider);
      if (!mounted) return null;
      ref.invalidate(apiChatConnectionProvider);
      if (_active?.provider == config.provider) {
        _active = _active!.copyWith(hasApiKey: false);
        _activeKeyId = null;
      }
      _applyConfig(config.copyWith(hasApiKey: false));
      return 'Claves guardadas eliminadas.';
    });
  }
}
