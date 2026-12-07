// api_provider_settings_form_fields.part.dart — Campos remotos del formulario de proveedor de IA.
part of 'api_provider_settings_card.dart';

/// Extension con los campos de proveedor remoto (URL, clave, modelo y pruebas).
extension _ApiProviderFormFields on _McpApiProviderSettingsCardState {
  /// Campos remotos con etiquetas limpias y sin colisión de bordes.
  List<Widget> _remoteFields(
    ApiProviderConfig config,
    AutomationVisualPalette visual,
    bool isDark,
  ) {
    final compatible = config.provider == ApiProviderKind.openAiCompatible;
    final inputBg = isDark ? Colors.white.withValues(alpha: 0.06) : Colors.white;
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(
        color: isDark
            ? Colors.white.withValues(alpha: 0.12)
            : Colors.black.withValues(alpha: 0.10),
        width: 0.6,
      ),
    );

    return [
      if (compatible) ...[
        Text(
          'URL base HTTPS',
          style: TextStyle(
            fontFamily: 'Inter',
            color: visual.text,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _url,
          enabled: !_busy,
          keyboardType: TextInputType.url,
          autocorrect: false,
          onChanged: (_) => _clearResult(clearModels: true),
          style: TextStyle(fontFamily: 'Inter', fontSize: 14, color: visual.text),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: inputBg,
            hintText: 'https://api.ejemplo.com/v1',
            hintStyle: TextStyle(
              fontFamily: 'Inter',
              fontSize: 14,
              color: visual.textMuted.withValues(alpha: 0.75),
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: inputBorder,
            enabledBorder: inputBorder,
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: visual.outline.withValues(alpha: 0.8), width: 1.2),
            ),
          ),
        ),
        const SizedBox(height: 12),
      ],
      ..._keyFields(config),
      const SizedBox(height: 12),
      Text(
        'Modelo API',
        style: TextStyle(
          fontFamily: 'Inter',
          color: visual.text,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
      ),
      const SizedBox(height: 6),
      TextField(
        controller: _model,
        enabled: !_busy,
        autocorrect: false,
        onChanged: (_) => _clearResult(),
        style: TextStyle(fontFamily: 'Inter', fontSize: 14, color: visual.text),
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: inputBg,
          hintText: 'ID del modelo',
          hintStyle: TextStyle(
            fontFamily: 'Inter',
            fontSize: 14,
            color: visual.textMuted.withValues(alpha: 0.75),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          border: inputBorder,
          enabledBorder: inputBorder,
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: visual.outline.withValues(alpha: 0.8), width: 1.2),
          ),
          suffixIcon: _models.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Elegir modelo del catálogo',
                  onPressed: _busy ? null : _pickModel,
                  icon: Icon(Icons.list_alt_outlined, color: visual.textMuted),
                ),
        ),
      ),
      const SizedBox(height: 10),
      Text(
        'Al activar la API, el proveedor recibe el texto necesario para responder en el chat.',
        style: TextStyle(color: visual.textMuted, fontSize: 12, height: 1.35),
      ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          OutlinedButton(
            onPressed: _busy ? null : _checkCatalog,
            style: OutlinedButton.styleFrom(
              foregroundColor: visual.text,
              side: BorderSide(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.18)
                    : Colors.black.withValues(alpha: 0.15),
                width: 0.8,
              ),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: Text(compatible ? 'Consultar modelos' : 'Validar clave'),
          ),
          OutlinedButton.icon(
            onPressed: _busy ? null : _openTestChat,
            style: OutlinedButton.styleFrom(
              foregroundColor: visual.text,
              side: BorderSide(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.18)
                    : Colors.black.withValues(alpha: 0.15),
                width: 0.8,
              ),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            icon: const Icon(Icons.chat_bubble_outline_rounded, size: 16),
            label: const Text('Abrir chat de prueba'),
          ),
        ],
      ),
      if (_catalogVerified || _responseVerified) ...[
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            if (_catalogVerified)
              Chip(
                avatar: Icon(Icons.verified_outlined, size: 16, color: visual.resolvedColors.success),
                label: const Text('Clave validada', style: TextStyle(fontSize: 12)),
              ),
            if (_responseVerified)
              Chip(
                avatar: Icon(Icons.check_rounded, size: 16, color: visual.resolvedColors.success),
                label: const Text('Respuesta verificada', style: TextStyle(fontSize: 12)),
              ),
          ],
        ),
      ],
    ];
  }
}
