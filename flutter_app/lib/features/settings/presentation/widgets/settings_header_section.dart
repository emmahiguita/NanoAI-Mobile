import 'package:flutter/material.dart';
import 'package:nanoai/core/widgets/navigation/nano_drawer_header.dart';
import 'package:nanoai/core/widgets/navigation/nano_glyph.dart';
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
            icon: NanoGlyph(type: NanoGlyphType.back, color: colors.onSurface),
            onPressed: () => _handleBack(context),
          ),
          Expanded(
            child: Text(
              'Ajustes',
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    ),
  );
}
