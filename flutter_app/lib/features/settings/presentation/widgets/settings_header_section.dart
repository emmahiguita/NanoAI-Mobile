import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:nanoai/core/widgets/navigation/nano_drawer_header.dart';
import 'package:go_router/go_router.dart';
import 'package:nanoai/core/theme/design_tokens.dart';

/// Integra el acceso del Drawer en la cabecera de Ajustes.
class SettingsHeaderSection extends StatelessWidget {
  final NanoColors colors;

  const SettingsHeaderSection({super.key, required this.colors});

  /// Ejecuta el retorno a la pantalla anterior o al dashboard principal de Inicio.
  void _handleBack(BuildContext context) {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).maybePop();
    } else {
      context.go('/dashboard');
    }
  }

  /// Construye la cabecera semántica con botón de retorno accesible.
  @override
  Widget build(BuildContext context) => NanoDrawerHeader(
    child: Semantics(
      header: true,
      child: Row(
        children: [
          IconButton(
            tooltip: 'Volver',
            icon: Icon(CupertinoIcons.back, size: 19, color: colors.onSurface),
            onPressed: () => _handleBack(context),
          ),
          Expanded(
            child: Text(
              'Ajustes',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 22,
                fontWeight: FontWeight.w800,
                height: 1.15,
                letterSpacing: -0.45,
                color: colors.onSurface,
                decoration: TextDecoration.none,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
