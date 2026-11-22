import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nanoai/core/services/nano_runtime_api.dart';
import 'package:nanoai/core/widgets/nano_screen_shell.dart';
import 'package:nanoai/core/widgets/navigation/nano_navigation_panel.dart';
import 'package:nanoai/features/automation/application/automation_coordinator_provider.dart'
    show ruleRegistryProvider;
import 'package:nanoai/features/automation/engine/agent_dependencies.dart'
    show systemGraphProvider;
import 'package:nanoai/features/automation/engine/messaging/messaging_package.dart';
import 'package:nanoai/features/automation/engine/system/system_capability.dart';
import 'package:nanoai/features/models/application/models_provider.dart';
import 'package:nanoai/features/models/domain/local_model.dart'
    show ModelDownloadState;
import '../automation_visual_theme.dart';
import '../widgets/whatsapp_onboarding_cards.dart';
import '../widgets/whatsapp_onboarding_checklist.dart';

/// WA-ONBOARDING-01 — Pantalla de activación inicial y verificación de WhatsApp.
///
/// Guía paso a paso al usuario para asegurar permisos y prerrequisitos antes
/// de habilitar la regla universal de WhatsApp con consentimiento explícito.
class WhatsAppOnboardingScreen extends ConsumerStatefulWidget {
  const WhatsAppOnboardingScreen({super.key});

  @override
  ConsumerState<WhatsAppOnboardingScreen> createState() =>
      _WhatsAppOnboardingScreenState();
}

class _WhatsAppOnboardingScreenState
    extends ConsumerState<WhatsAppOnboardingScreen>
    with WidgetsBindingObserver {
  Map<dynamic, dynamic>? _automationStatus;
  bool _activating = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.invalidate(systemGraphProvider);
      _refreshStatus();
    }
  }

  Future<void> _refreshStatus() async {
    try {
      final status = await NanoRuntimeApi.instance.automationBackgroundStatus();
      if (mounted) setState(() => _automationStatus = status);
    } on Object catch (e) {
      debugPrint(
        '[WhatsAppOnboardingScreen] Error refreshing background status: $e',
      );
    }
  }

  Future<void> _activateWhatsApp({
    required bool waActive,
    required bool bgEnabled,
  }) async {
    if (_activating) return;
    setState(() => _activating = true);
    try {
      final registry = ref.read(ruleRegistryProvider);
      if (!waActive) registry.seedWhatsAppRule(MessagingPackage.whatsapp);
      if (!bgEnabled) {
        await NanoRuntimeApi.instance.setBackgroundAutomation(true);
        await _refreshStatus();
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Automatización de WhatsApp activada con éxito.'),
        ),
      );
      context.pop();
    } finally {
      if (mounted) setState(() => _activating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final registry = ref.watch(ruleRegistryProvider);
    final graph = ref.watch(systemGraphProvider).valueOrNull;
    final modelsState = ref.watch(modelsProvider);
    final status = _automationStatus;

    final notifAvailable =
        (graph?.availabilityOf(SystemCapability.readNotifications).isAvailable ??
            false) ||
        (status?['listenerGranted'] == true);
    final isBatteryExempt = status?['batteryIgnored'] == true;
    final bgEnabled = status?['backgroundEnabled'] == true;
    final hasModel =
        modelsState.models.any(
          (m) => m.downloadState == ModelDownloadState.installed || m.active,
        ) ||
        modelsState.detected.isNotEmpty;
    final waActive = registry.isWhatsAppRuleActive(MessagingPackage.whatsapp);
    final allReady = notifAvailable && isBatteryExempt && bgEnabled && hasModel;

    final checklist = WhatsAppOnboardingChecklist(
      notifAvailable: notifAvailable,
      isBatteryExempt: isBatteryExempt,
      bgEnabled: bgEnabled,
      hasModel: hasModel,
      waActive: waActive,
      onRequestNotifications: () async {
        await NanoRuntimeApi.instance.requestNotificationAccess();
        ref.invalidate(systemGraphProvider);
        await _refreshStatus();
      },
      onRequestBattery: () async {
        await NanoRuntimeApi.instance.requestBatteryExemption();
        await Future<void>.delayed(const Duration(milliseconds: 1200));
        if (mounted) await _refreshStatus();
      },
      onToggleBackground: () async {
        await NanoRuntimeApi.instance.setBackgroundAutomation(!bgEnabled);
        await _refreshStatus();
      },
      onConfigureModels: () => context.go('/models'),
      onEnableRule: () {
        if (!waActive) registry.seedWhatsAppRule(MessagingPackage.whatsapp);
      },
    );
    final activateButton = WhatsAppOnboardingActivateButton(
      waActive: waActive,
      allReady: allReady,
      accentColor: visual.accent,
      busy: _activating,
      onPressed: () =>
          _activateWhatsApp(waActive: waActive, bgEnabled: bgEnabled),
    );

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const AutomationBackdrop(),
          NanoShellBarScope(
            slotId: 'whatsapp_onboarding',
            child: SafeArea(
              child: NanoScreenShell(
                title: 'Activación de WhatsApp',
                showBack: true,
                body: WhatsAppOnboardingResponsiveBody(
                  allReady: allReady,
                  checklist: checklist,
                  activateButton: activateButton,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
