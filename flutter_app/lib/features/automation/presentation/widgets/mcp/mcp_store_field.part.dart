part of 'mcp_store_components.dart';

/// Extension con el campo de formulario estilizado con contraste Liquid Glass.
extension _McpStoreField on _McpConnectionScreenState {
  /// Campo con etiqueta externa clara, fondo traslúcido y borde sin intersección.
  Widget _field(
    TextEditingController controller,
    String label,
    AutomationVisualPalette visual,
    bool isDark, {
    bool secret = false,
    TextInputType? type,
    String? hint,
  }) {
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

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Inter',
              color: visual.text,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: controller,
            enabled: !_busy,
            keyboardType: secret ? TextInputType.visiblePassword : type,
            obscureText: secret,
            autocorrect: false,
            enableSuggestions: false,
            onChanged: (_) {
              if (_feedback != null) setState(() => _feedback = null);
            },
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 14,
              color: visual.text,
            ),
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: inputBg,
              hintText: hint,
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
                borderSide: BorderSide(
                  color: visual.outline.withValues(alpha: 0.8),
                  width: 1.2,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
