import 'package:flutter/material.dart';
import '../../../../core/theme/design_tokens.dart';

/// Campos de entrada y conmutadores para el diálogo de Cuenta de Google.
///
/// 1. Qué hace: Renderiza los campos de texto estilizados y conmutadores de sincronización.
/// 2. Para qué sirve: Desacopla la vista de campos de formulario de [GoogleAccountDialog] cumpliendo SRP.
/// 3. Cómo funciona: Utiliza `TextField` con estilo Liquid Glass y `SwitchListTile` compacto.
/// 4. Entradas y salidas: Controladores de texto, valores booleanos y callbacks de cambio.
/// 5. Dependencias: [NanoColors], `Theme.of(context)`.
/// 6. Estado modificado: Ninguno propio (StatelessWidget puro).
/// 7. Errores controlados: Aplica tipos de teclado apropiados (`TextInputType.emailAddress`).
/// 8. Responsabilidad arquitectónica: Capa Presentation/Account (campos de configuración Google).
class GoogleAccountDialogFields extends StatelessWidget {
  final TextEditingController nameController;
  final TextEditingController emailController;
  final bool browserAgentEnabled;
  final bool googleSearchEnabled;
  final bool cloudSyncEnabled;
  final ValueChanged<bool> onToggleBrowserAgent;
  final ValueChanged<bool> onToggleGoogleSearch;
  final ValueChanged<bool> onToggleCloudSync;
  final NanoColors colors;

  const GoogleAccountDialogFields({
    super.key,
    required this.nameController,
    required this.emailController,
    required this.browserAgentEnabled,
    required this.googleSearchEnabled,
    required this.cloudSyncEnabled,
    required this.onToggleBrowserAgent,
    required this.onToggleGoogleSearch,
    required this.onToggleCloudSync,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _fieldLabel('Nombre de la cuenta', colors),
        const SizedBox(height: 6),
        _inputField(
          controller: nameController,
          icon: Icons.person_rounded,
          iconColor: colors.primary,
          colors: colors,
        ),
        const SizedBox(height: 12),
        _fieldLabel('Correo electrónico de Google', colors),
        const SizedBox(height: 6),
        _inputField(
          controller: emailController,
          icon: Icons.mail_rounded,
          iconColor: const Color(0xFFEA4335),
          colors: colors,
          keyboardType: TextInputType.emailAddress,
        ),
        const SizedBox(height: 14),
        _switch(
          'Agente de navegación web',
          'Consultas y tareas web mediante sesión de navegador',
          browserAgentEnabled,
          onToggleBrowserAgent,
          colors,
        ),
        _switch(
          'Búsqueda web integrada',
          'Consultas en tiempo real y fuentes en vivo',
          googleSearchEnabled,
          onToggleGoogleSearch,
          colors,
        ),
        _switch(
          'Sincronización en la nube',
          'Mantiene tu configuración sincronizada',
          cloudSyncEnabled,
          onToggleCloudSync,
          colors,
        ),
      ],
    );
  }

  Widget _switch(
    String title,
    String subtitle,
    bool value,
    ValueChanged<bool> onChanged,
    NanoColors colors,
  ) =>
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        dense: true,
        title: Text(
          title,
          style: TextStyle(
            color: colors.onSurface,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: TextStyle(color: colors.onSurfaceVariant, fontSize: 11),
        ),
        value: value,
        activeThumbColor: colors.primary,
        onChanged: onChanged,
      );

  Widget _fieldLabel(String text, NanoColors colors) => Text(
    text,
    style: TextStyle(
      color: colors.onSurfaceVariant,
      fontSize: 12,
      fontWeight: FontWeight.w600,
    ),
  );

  Widget _inputField({
    required TextEditingController controller,
    required IconData icon,
    required Color iconColor,
    required NanoColors colors,
    TextInputType? keyboardType,
  }) =>
      TextField(
        controller: controller,
        style: TextStyle(color: colors.onSurface, fontSize: 14),
        keyboardType: keyboardType,
        decoration: InputDecoration(
          filled: true,
          fillColor: colors.surfaceVariant.withValues(alpha: 0.50),
          prefixIcon: Icon(icon, color: iconColor, size: 18),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: colors.outline.withValues(alpha: 0.20)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: colors.primary, width: 1.5),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        ),
      );
}
