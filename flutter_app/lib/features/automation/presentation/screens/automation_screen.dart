// automation_screen.dart
//
// QUÉ HACE:
// Pantalla raíz del branch Inicio; aplica el tema visual de automatización,
// el fondo ambiental y monta [AutomationDashboard] con navegación a Mensajería.
//
// CÓMO FUNCIONA:
// Observa `themeMode` en [settingsProvider] y despacha únicamente los flujos
// operativos de Inicio (Mensajería), dejando perfiles, reglas y diagnóstico en
// Mensajería y Ajustes (`/settings`).
//
// POR QUÉ EXISTE:
// Mantiene Inicio ligero, sin rutas muertas ni dependencias de pantallas de configuración.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nanoai/core/providers/settings_provider.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/widgets/navigation/nano_navigation_panel.dart';

import '../automation_visual_theme.dart';
import '../messaging_center/messaging_ambient_backdrop.dart';
import '../widgets/automation_dashboard.dart';

/// Centro de control operativo de Inicio con soporte Adaptive Glass.
class AutomationScreen extends ConsumerWidget {
  final bool isEmbeddedInShell;

  const AutomationScreen({super.key, this.isEmbeddedInShell = false});

  /// Construye la pantalla de Inicio con el mismo fondo ambiental que Mensajería.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final visualMode = AutomationVisual.modeFromSetting(
      ref.watch(settingsProvider.select((settings) => settings.themeMode)),
    );

    return AnimatedTheme(
      data: AutomationVisual.theme(context, mode: visualMode),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      child: Builder(
        builder: (context) {
          final resolvedColors = NanoThemeExtension.of(context).colors;
          final isDark = Theme.of(context).brightness == Brightness.dark;
          // Misma base que MessagingCenterView para evitar cortes con el fundido inferior.
          final baseColor = isDark
              ? resolvedColors.background
              : const Color(0xFFF8FAFC);

          final dashboardBody = Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fill(child: ColoredBox(color: baseColor)),
              MessagingAmbientBackdrop(isDark: isDark),
              SafeArea(
                top: true,
                bottom: false,
                child: AutomationDashboard(
                  onMessagesTap: () => context.push('/automation/messages'),
                ),
              ),
            ],
          );

          if (isEmbeddedInShell) {
            return dashboardBody;
          }
          return Scaffold(
            backgroundColor: baseColor,
            resizeToAvoidBottomInset: false,
            body: NanoShellBarScope(child: dashboardBody),
          );
        },
      ),
    );
  }
}
