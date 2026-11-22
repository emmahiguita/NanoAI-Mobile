import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/theme/nano_type.dart';
import 'package:nanoai/core/widgets/navigation/nano_navigation_panel.dart';
import '../automation_layout.dart';
import 'whatsapp_onboarding_cards.dart';
import 'whatsapp_onboarding_checklist_tile.dart';

/// Lista de los 5 prerrequisitos necesarios para habilitar WhatsApp en Nano.
class WhatsAppOnboardingChecklist extends StatelessWidget {
  const WhatsAppOnboardingChecklist({
    super.key,
    required this.notifAvailable,
    required this.isBatteryExempt,
    required this.bgEnabled,
    required this.hasModel,
    required this.waActive,
    required this.onRequestNotifications,
    required this.onRequestBattery,
    required this.onToggleBackground,
    required this.onConfigureModels,
    required this.onEnableRule,
  });

  final bool notifAvailable;
  final bool isBatteryExempt;
  final bool bgEnabled;
  final bool hasModel;
  final bool waActive;
  final VoidCallback onRequestNotifications;
  final VoidCallback onRequestBattery;
  final VoidCallback onToggleBackground;
  final VoidCallback onConfigureModels;
  final VoidCallback onEnableRule;

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'CHECKLIST DE ACTIVACIÓN',
          style: NanoType.label(
            colors.onSurfaceVariant,
          ).copyWith(letterSpacing: 0.8),
        ),
        const SizedBox(height: NanoSpacing.sm),
        WhatsAppOnboardingChecklistTile(
          icon: Icons.notifications_active_rounded,
          title: '1. Acceso a notificaciones',
          subtitle:
              'Permite a Nano leer mensajes entrantes y responder con RemoteInput.',
          isComplete: notifAvailable,
          actionLabel: notifAvailable ? 'Listo' : 'Conceder',
          onAction: onRequestNotifications,
        ),
        const SizedBox(height: NanoSpacing.sm),
        WhatsAppOnboardingChecklistTile(
          icon: Icons.battery_charging_full_rounded,
          title: '2. Exención de batería',
          subtitle:
              'Evita que el sistema cierre Nano cuando la pantalla se apaga.',
          isComplete: isBatteryExempt,
          actionLabel: isBatteryExempt ? 'Listo' : 'Conceder',
          onAction: onRequestBattery,
        ),
        const SizedBox(height: NanoSpacing.sm),
        WhatsAppOnboardingChecklistTile(
          icon: Icons.sync_rounded,
          title: '3. Segundo plano (Background)',
          subtitle:
              'Servicio residente para procesar eventos sin abrir la app.',
          isComplete: bgEnabled,
          actionLabel: bgEnabled ? 'Activo' : 'Activar',
          onAction: onToggleBackground,
        ),
        const SizedBox(height: NanoSpacing.sm),
        WhatsAppOnboardingChecklistTile(
          icon: Icons.memory_rounded,
          title: '4. Modelo local configurado',
          subtitle: hasModel
              ? 'Modelo local descargado o detectado'
              : 'Selecciona o descarga un modelo GGUF en la sección Modelos.',
          isComplete: hasModel,
          actionLabel: hasModel ? 'Listo' : 'Configurar',
          onAction: onConfigureModels,
        ),
        const SizedBox(height: NanoSpacing.sm),
        WhatsAppOnboardingChecklistTile(
          icon: Icons.chat_rounded,
          title: '5. Regla de WhatsApp activa',
          subtitle: waActive
              ? 'Regla de respuesta universal habilitada'
              : 'Opt-in requerido para habilitar respuestas en WhatsApp',
          isComplete: waActive,
          actionLabel: waActive ? 'Activo' : 'Activar',
          onAction: onEnableRule,
        ),
      ],
    );
  }
}

/// Contenedor adaptativo (vertical / horizontal) para la pantalla de WhatsApp.
class WhatsAppOnboardingResponsiveBody extends StatelessWidget {
  const WhatsAppOnboardingResponsiveBody({
    super.key,
    required this.allReady,
    required this.checklist,
    required this.activateButton,
  });

  final bool allReady;
  final Widget checklist;
  final Widget activateButton;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isLandscape =
            MediaQuery.orientationOf(context) == Orientation.landscape &&
            constraints.maxWidth >= 560;
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            NanoSpacing.md,
            NanoSpacing.md,
            NanoSpacing.md,
            isLandscape
                ? kNanoBarScrollReserveLandscape
                : kNanoBarScrollReserve,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: isLandscape
                    ? 960
                    : AutomationLayout.contentMaxWidth(context),
              ),
              child: isLandscape
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 4,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const WhatsAppOnboardingHeaderCard(),
                              const SizedBox(height: NanoSpacing.md),
                              WhatsAppOnboardingStatusCard(allReady: allReady),
                              const SizedBox(height: NanoSpacing.lg),
                              activateButton,
                            ],
                          ),
                        ),
                        const SizedBox(width: NanoSpacing.md),
                        Expanded(flex: 5, child: checklist),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const WhatsAppOnboardingHeaderCard(),
                        const SizedBox(height: NanoSpacing.lg),
                        checklist,
                        const SizedBox(height: NanoSpacing.xl),
                        activateButton,
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }
}
