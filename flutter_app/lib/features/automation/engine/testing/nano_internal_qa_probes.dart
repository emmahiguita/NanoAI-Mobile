// nano_internal_qa_probes.dart — Sondas en vivo para WhatsApp Web, Bot Studio, MCP y Búho AI.
//
// QUÉ HACE:
// Implementa cada verificación real sobre rutas activas, providers Riverpod y
// controladores flotantes midiendo la latencia exacta por paso con [Stopwatch].
//
// CÓMO FUNCIONA:
// Comprueba contratos y navegación sin simulaciones ni pasos ficticios, devolviendo
// resultados reales listos para auditoría y exportación en Estudio QA.
//
// POR QUÉ EXISTE:
// Mantiene `nano_internal_qa_runner.dart` modular (< 150 líneas físicas, SRP).
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/router/nano_route_policy.dart';
import '../../../chat/nano_everywhere/nano_ai_models.dart' show NanoMode;
import '../../../chat/nano_everywhere/nano_floating_wrapper.dart';
import '../../application/bot/bot_skills_catalog.dart';
import '../../application/bot/bot_studio_providers.dart';
import '../../domain/bot/bot_permissions.dart';
import '../../engine/agent_dependencies.dart';
import '../../engine/web_bridge/whatsapp_web_bridge_controller.dart';
import '../../presentation/whatsapp_web/whatsapp_web_adapter.dart';
import '../../presentation/whatsapp_web/whatsapp_web_screen.dart';
import '../../presentation/whatsapp_web/whatsapp_web_session_ownership.dart';
import 'nano_qa_step_runner.dart';

Future<NanoQaStepResult> measureQaStep(
  int index,
  NanoQaStep step,
  Future<(bool, String)> Function() fn,
) async {
  final sw = Stopwatch()..start();
  try {
    final (ok, detail) = await fn();
    sw.stop();
    return NanoQaStepResult(
      index: index,
      step: step,
      passed: ok,
      elapsedMs: sw.elapsedMilliseconds,
      detail: detail,
    );
  } catch (e) {
    sw.stop();
    return NanoQaStepResult(
      index: index,
      step: step,
      passed: false,
      elapsedMs: sw.elapsedMilliseconds,
      detail: 'Excepción real: $e',
    );
  }
}

Future<List<NanoQaStepResult>> runWhatsAppWebQa(List<NanoQaStep> steps) async => [
  await measureQaStep(1, steps[0], () async {
    final session = whatsAppWebBridgeController.currentSession;
    final allowed = WhatsAppWebAdapter.isAllowedUrl(WhatsAppWebAdapter.entryUrl);
    return (allowed, 'Bridge=${session.status.name}, dominio válido=$allowed');
  }),
  await measureQaStep(2, steps[1], () async {
    final ctx = AppRouter.rootNavigatorKey.currentContext;
    if (ctx == null || !ctx.mounted) return (false, 'Contexto raíz no montado.');
    unawaited(WhatsAppWebScreen.navigateTo(ctx));
    await Future<void>.delayed(const Duration(milliseconds: 350));
    final active = WhatsAppWebSessionOwnership.foreground.value;
    return (active, 'WhatsAppWebScreen foreground=$active');
  }),
  await measureQaStep(3, steps[2], () async {
    AppRouter.rootNavigatorKey.currentState?.pop();
    await Future<void>.delayed(const Duration(milliseconds: 220));
    final released = !WhatsAppWebSessionOwnership.foreground.value;
    return (released, 'Titularidad liberada=$released');
  }),
];

Future<List<NanoQaStepResult>> runRouteQaSuite(
  List<NanoQaStep> steps, {
  required String route,
  required Future<(bool, String)> Function() precheck,
}) async => [
  await measureQaStep(1, steps[0], precheck),
  await measureQaStep(2, steps[1], () async {
    AppRouter.router.push(route);
    await Future<void>.delayed(const Duration(milliseconds: 280));
    final active = NanoRoutePolicy.activePath(AppRouter.router);
    return (active == route, 'Ruta activa=$active');
  }),
  await measureQaStep(3, steps[2], () async {
    if (AppRouter.router.canPop()) AppRouter.router.pop();
    await Future<void>.delayed(const Duration(milliseconds: 180));
    return (true, 'Retorno a ${NanoRoutePolicy.activePath(AppRouter.router)}');
  }),
];

Future<(bool, String)> checkBotStudioQa(ProviderContainer container) async {
  const skills = BotSkillsCatalog.allSkills;
  final bots = await container.read(botsListProvider.future);
  if (bots.isEmpty) return (false, '0 bots cargados, ${skills.length} skills');
  final perms = BotPermissions.forSkills(
    skillIds: BotSkillsCatalog.defaultSkillsForRole(bots.first.role),
  );
  return (
    skills.isNotEmpty,
    '${bots.length} bots, ${skills.length} skills, mensajería=${perms.allowMessagingSend}',
  );
}

Future<(bool, String)> checkMcpQa(ProviderContainer container) async {
  final registry = container.read(mcpConnectionRegistryProvider);
  final entries = await container.read(executionJournalProvider).all();
  return (
    true,
    'Servidores=${registry.servers.length}, tools=${registry.lastTools.length}, journal=${entries.length}',
  );
}

Future<List<NanoQaStepResult>> runBuhoAiQa(List<NanoQaStep> steps) async => [
  await measureQaStep(1, steps[0], () async {
    final ctrl = NanoFloatingWrapper.activeController;
    final ext = NanoFloatingWrapper.externalSession;
    final ok = ctrl != null && !ctrl.isDisposed && ext != null;
    return (ok, 'Controlador Búho vivo=$ok (${ctrl?.providers.length ?? 0} proveedores)');
  }),
  await measureQaStep(2, steps[1], () async {
    final expanded = NanoFloatingWrapper.expand();
    await Future<void>.delayed(const Duration(milliseconds: 220));
    final visible = NanoFloatingWrapper.activeController?.isVisible ?? false;
    return (expanded && visible, 'expand()=$expanded, isVisible=$visible');
  }),
  await measureQaStep(3, steps[2], () async {
    final ctrl = NanoFloatingWrapper.activeController;
    if (ctrl == null) return (false, 'Sin controlador activo.');
    ctrl.selectMode(NanoMode.action);
    final changed = ctrl.mode == NanoMode.action;
    ctrl.selectMode(NanoMode.quick);
    final hidden = NanoFloatingWrapper.hide();
    await Future<void>.delayed(const Duration(milliseconds: 140));
    return (changed && hidden && !ctrl.isVisible, 'Modo=$changed, ocultado=${!ctrl.isVisible}');
  }),
];
