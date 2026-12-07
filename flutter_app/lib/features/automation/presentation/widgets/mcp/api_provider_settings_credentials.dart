part of 'api_provider_settings_card.dart';

/// Agrupa las acciones de clave sin confundir el secreto guardado y su reemplazo.
extension _ApiProviderCredentials on _McpApiProviderSettingsCardState {
  List<Widget> _keyFields(ApiProviderConfig config) {
    final visual = AutomationVisual.of(context);
    final isDark = visual.isDark;
    final label = _replaceSelectedKey
        ? 'Clave de reemplazo'
        : config.hasApiKey
        ? 'Añadir clave API'
        : 'Clave API';
    return [
      ..._savedKeyTiles(config),
      if (config.hasApiKey)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Wrap(
            spacing: 4,
            children: [
              TextButton.icon(
                onPressed: _busy ? null : () => _viewSavedKeys(config.provider),
                icon: const Icon(Icons.lock_outline_rounded, size: 16),
                label: const Text('Ver guardada', style: TextStyle(fontSize: 12)),
              ),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => _editSelectedKey(replace: !_replaceSelectedKey),
                child: Text(
                  _replaceSelectedKey ? 'Añadir otra' : 'Reemplazar',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              TextButton(
                onPressed: _busy ? null : _clearKey,
                child: const Text('Eliminar todas', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
        ),
      Text(
        label,
        style: TextStyle(
          color: visual.text,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
      ),
      const SizedBox(height: 6),
      TextField(
        controller: _key,
        focusNode: _keyFocus,
        enabled: !_busy,
        obscureText: !_showKey,
        autocorrect: false,
        enableSuggestions: false,
        keyboardType: TextInputType.visiblePassword,
        onChanged: (_) => _clearResult(clearModels: true, refresh: true),
        style: TextStyle(fontSize: 14, color: visual.text),
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: isDark
              ? Colors.white.withValues(alpha: 0.06)
              : Colors.white,
          hintText: config.hasApiKey
              ? 'Campo vacío usa la clave guardada'
              : 'Pega la clave aquí',
          hintStyle: TextStyle(fontSize: 13, color: visual.textMuted),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 12,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.12)
                  : Colors.black.withValues(alpha: 0.10),
              width: 0.6,
            ),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.12)
                  : Colors.black.withValues(alpha: 0.10),
              width: 0.6,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: visual.outline.withValues(alpha: 0.8), width: 1.2),
          ),
          suffixIcon: IconButton(
            tooltip: _showKey ? 'Ocultar clave' : 'Mostrar clave escrita',
            onPressed: _busy ? null : () => setState(() => _showKey = !_showKey),
            icon: Icon(
              _showKey
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              size: 20,
              color: visual.textMuted,
            ),
          ),
        ),
      ),
    ];
  }

  /// El diálogo es local y solo lee el almacén al pedir mostrar la clave.
  Future<void> _viewSavedKeys(ApiProviderKind provider) {
    final store = _store;
    return showDialog<void>(
      context: context,
      builder: (_) => _SavedApiKeysDialog(
        provider: provider,
        readKeys: () => store.readApiKeys(provider),
      ),
    );
  }
}
