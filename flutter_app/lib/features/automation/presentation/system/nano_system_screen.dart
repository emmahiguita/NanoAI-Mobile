import 'package:flutter/material.dart';
import '../../../../core/widgets/nano_screen_shell.dart';
import '../../../settings/presentation/screens/settings_screen.dart';

/// Compatibilidad del acceso desde Inicio: muestra el mismo centro canonico de Ajustes.
class NanoSystemScreen extends StatelessWidget {
  const NanoSystemScreen({super.key});

  /// El shell conserva retorno y area segura sin otra copia de formularios o proveedores.
  @override
  Widget build(BuildContext context) => const NanoScreenShell(
    title: 'Ajustes',
    hideHeader: true,
    body: SettingsScreen(),
  );
}
