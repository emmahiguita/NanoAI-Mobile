part of 'personalization_studio_screen.dart';

/// PERSONALIZATION-STUDIO-WHATSAPP-PICKER-BODY — Cuerpo del selector de contactos.
///
/// **QUÉ HACE:**
/// Muestra el estado de carga, solicitud de permiso o lista filtrable de contactos
/// de WhatsApp con colores semánticos adaptados a Modo Claro y Modo Oscuro.
extension _WhatsAppContactPickerBodyExt on _WhatsAppContactPickerDialogState {
  Widget _buildPickerBody(
    BuildContext context,
    bool isDark,
    NanoColors colors,
  ) {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(
          color: Color(0xFF25D366),
          strokeWidth: 2,
        ),
      );
    }
    if (!_hasPermission) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.security, size: 36, color: colors.textTertiary),
          const SizedBox(height: 10),
          Text(
            'Acceso a contactos requerido',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'NanoAI identifica automáticamente los contactos con WhatsApp en tu libreta.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 10, color: colors.textSecondary),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF25D366),
              foregroundColor: Colors.black,
            ),
            onPressed: _requestPermission,
            icon: const Icon(Icons.check_circle_outline, size: 14),
            label: const Text(
              'Permitir acceso',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      );
    }

    final borderSide = BorderSide(
      color: isDark ? const Color(0x22FFFFFF) : colors.borderPrimaryColor,
    );
    final greenText = isDark ? const Color(0xFF25D366) : colors.success;

    return Column(
      children: [
        TextField(
          controller: _searchCtrl,
          onChanged: _onSearch,
          style: TextStyle(fontSize: 11, color: colors.textPrimary),
          decoration: InputDecoration(
            isDense: true,
            hintText: 'Buscar en ${_all.length} contactos de WhatsApp...',
            hintStyle: TextStyle(fontSize: 10.5, color: colors.textTertiary),
            prefixIcon: const Icon(
              Icons.search,
              size: 14,
              color: Color(0xFF25D366),
            ),
            filled: true,
            fillColor: isDark
                ? const Color(0x0CFFFFFF)
                : colors.backgroundSecondary,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.zero,
              borderSide: borderSide,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.zero,
              borderSide: borderSide,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.zero,
              borderSide: borderSide,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: _filtered.isEmpty
              ? Center(
                  child: Text(
                    _all.isEmpty
                        ? 'No se encontraron contactos con WhatsApp'
                        : 'Sin coincidencias',
                    style: TextStyle(fontSize: 11, color: colors.textSecondary),
                  ),
                )
              : ListView.separated(
                  itemCount: _filtered.length,
                  separatorBuilder: (_, __) => Divider(
                    height: 1,
                    color: isDark
                        ? const Color(0x12FFFFFF)
                        : colors.borderSecondaryColor,
                  ),
                  itemBuilder: (_, i) {
                    final c = _filtered[i];
                    return ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 0,
                      ),
                      leading: CircleAvatar(
                        radius: 14,
                        backgroundColor: const Color(0x2525D366),
                        child: Text(
                          c.name.isNotEmpty ? c.name[0].toUpperCase() : '?',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: greenText,
                          ),
                        ),
                      ),
                      title: Text(
                        c.name,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        c.number.isNotEmpty ? c.number : c.jid,
                        style: TextStyle(
                          fontSize: 9.5,
                          color: colors.textSecondary,
                        ),
                      ),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0x1825D366),
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(
                            color: const Color(0x4025D366),
                            width: 0.6,
                          ),
                        ),
                        child: Text(
                          c.isBusiness ? 'WhatsApp Business' : 'WhatsApp',
                          style: TextStyle(
                            fontSize: 8.5,
                            color: greenText,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      onTap: () => Navigator.of(context).pop(c),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
