import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/widgets/navigation/nano_drawer_drop_button.dart';
import 'package:nanoai/core/widgets/navigation/nano_glyph.dart';
import 'package:nanoai/core/widgets/navigation/nano_nav_mode_provider.dart';
import 'package:go_router/go_router.dart';
import 'package:nanoai/core/theme/design_tokens.dart';

/// Integra el acceso del Drawer en la cabecera de Ajustes.
class SettingsHeaderSection extends ConsumerWidget {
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
  Widget build(BuildContext context, WidgetRef ref) {
    final navigation = ref.watch(nanoNavModeProvider);
    final notifier = ref.read(nanoNavModeProvider.notifier);
    final drawer = navigation.isDrawerMode && !navigation.isDrawerOpen
        ? NanoDrawerDropButton(
            onOpen: notifier.openDrawer,
            onRestoreBar: notifier.convertToBottomBar,
            onSideChange: (right) => notifier.setDrawerSide(onRight: right),
          )
        : null;
    return Semantics(
      header: true,
      child: Row(
        children: [
          if (drawer != null && !navigation.drawerOnRight) drawer,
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
          if (drawer != null && navigation.drawerOnRight) drawer,
        ],
      ),
    );
  }
}
