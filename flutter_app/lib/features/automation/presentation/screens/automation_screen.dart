import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nanoai/core/providers/settings_provider.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/theme/nano_transitions.dart';
import 'package:nanoai/core/theme/nano_hero_source.dart';
import 'package:nanoai/core/theme/nano_hero_zoom_route.dart';
import 'package:nanoai/core/widgets/navigation/nano_navigation_panel.dart';

import '../automation_visual_theme.dart';
import '../business/nano_business_screen.dart';
import '../messaging_center/messaging_ambient_backdrop.dart';
import '../widgets/automation_dashboard.dart';
import 'automation_dev_screen.dart';
import 'automation_rules_screen.dart';
import '../personal/nano_personal_screen.dart';

/// Centro de control operativo de NanoAutomation con soporte Adaptive Glass.
///
/// 1. Qué hace: Ensambla el dashboard principal de automatización y despacha la navegación
///    hacia Ajustes (`/settings`), Mensajes, Reglas, Nano Negocio y Nano Personal.
/// 2. Para qué sirve: Mantiene sincronizado el tema visual del módulo y evita apilar Ajustes
///    dentro del branch de Inicio para no arrastrar la barra de órdenes a `/settings`.
/// 3. Cómo funciona: Observa `themeMode` en [settingsProvider] y dirige [_openSettings]
///    a la rama canónica `/settings` del router principal.
/// 4. Entradas y salidas: Recibe [isEmbeddedInShell].
/// 5. Dependencias: Riverpod, `go_router`, [AutomationDashboard] y [AutomationVisual].
/// 6. Estado modificado: Ninguno local; delega navegación al router.
/// 7. Errores controlados: Preserva SafeArea superior sin recortar el área inferior del dock.
/// 8. Responsabilidad arquitectónica: Capa Presentation (pantalla raíz del branch Inicio).
class AutomationScreen extends ConsumerWidget {
  final bool isEmbeddedInShell;

  const AutomationScreen({super.key, this.isEmbeddedInShell = false});

  /// Construye la pantalla de Inicio con el mismo fondo ambiental que Mensajería.
  ///
  /// Coloca [MessagingAmbientBackdrop] sobre el color base del tema antes del
  /// [SafeArea] para que el paisaje superior llegue de borde a borde tras la barra
  /// de estado sin solapar los controles interactivos de [AutomationDashboard].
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
                  onSettingsTap: () => _openSettings(context),
                  onMessagesTap: () => context.push('/automation/messages'),
                  onRulesTap: () => _openRules(context),
                  onBusinessTap: _openBusiness,
                  onPersonalAgentTap: _openPersonalAgent,
                  onDevTap: () => _openDev(context),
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

  /// Navega a la rama canónica `/settings` para aislar el slot del dock inferior.
  static void _openSettings(BuildContext context) {
    context.go('/settings');
  }

  static void _openDev(BuildContext context) {
    Navigator.of(context).push(
      nanoGlassPageRoute<void>(builder: (_) => const AutomationDevScreen()),
    );
  }

  static void _openRules(BuildContext context) {
    Navigator.of(context).push(
      nanoGlassPageRoute<void>(builder: (_) => const AutomationRulesScreen()),
    );
  }

  static void _openBusiness(BuildContext context) {
    Navigator.of(context).push(
      nanoHeroZoomRoute<void>(
        originContext: context,
        tag: nanoBusinessHeroTag,
        builder: (_) => const NanoBusinessScreen(),
      ),
    );
  }

  static void _openPersonalAgent(BuildContext context) {
    Navigator.of(context).push(
      nanoHeroZoomRoute<void>(
        originContext: context,
        tag: nanoPersonalHeroTag,
        builder: (_) => const NanoPersonalScreen(),
      ),
    );
  }
}
