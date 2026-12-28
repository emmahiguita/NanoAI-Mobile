// nano_nav_voice_dispatcher.dart — Despachador de comandos de voz desde la barra de navegación.
// QUÉ HACE: Traduce frases habladas o escritas en navegación real de Nano, acciones YouTube/Browser
// y búsquedas, ejecutando el comando al terminar el dictado sin dejarlo atascado como borrador.
// CÓMO FUNCIONA: Normaliza muletillas ("oye nano"), prioriza comandos YouTube/Browser y rutas
// explícitas de `NanoVoiceRouteCatalog`, y respeta filtros locales cuando no hay verbo de navegación.
// POR QUÉ EXISTE: Inyecta control por voz en la barra universal manteniendo `nano_nav_search_panel.dart` < 200L.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../features/automation/engine/voice/orchestration/nano_voice_route_catalog.dart';
import '../../../features/automation/engine/voice/orchestration/voice_action_orchestrator.dart';
import '../../../features/automation/presentation/whatsapp_web/whatsapp_web_screen.dart';
import '../../../features/automation/presentation/widgets/nano_qa_report_sheet.dart';
import '../../../features/chat/application/nano_youtube_command_matcher.dart';
import '../../../features/chat/nano_everywhere/nano_floating_wrapper.dart';
import '../../router/app_router.dart';
import '../../router/nano_route_policy.dart';

abstract final class NanoNavVoiceDispatcher {
  static final RegExp _wakePrefixRe = RegExp(
    r'^(?:(?:oye|hey|hola)\s+)?nano\s*,?\s+',
    caseSensitive: false,
  );
  static final RegExp _navVerbPrefixRe = RegExp(
    r'^(?:abre|abrir|entra\s+a|ve\s+a|ir\s+a|cambia\s+a|pasa\s+a|muestra|mostrar)\s+',
    caseSensitive: false,
  );

  /// Elimina invocaciones iniciales y puntuación de cierre típica del dictado ASR.
  static String normalizeSpoken(String raw) => raw
      .trim()
      .replaceFirst(_wakePrefixRe, '')
      .replaceAll(RegExp(r'[.!?¡¿]+$'), '')
      .trim();

  /// Indica si [query] apunta a una operación YouTube/Browser o a una ruta interna explícita.
  static bool canHandleDirectly(String query, {bool requireNavVerbForRoutes = false}) {
    final clean = normalizeSpoken(query);
    if (clean.isEmpty) return false;
    if (NanoYouTubeCommandMatcher.tryMatch(clean) != null) return true;
    if (_resolveSpecialAction(clean, requireNavVerb: requireNavVerbForRoutes) != null) {
      return true;
    }
    return _resolveRouteIfIntent(
          clean,
          requireNavVerb: requireNavVerbForRoutes,
        ) !=
        null;
  }

  /// Ejecuta comandos globales de YouTube/Navegador/rutas de Nano; devuelve `true` si lo resolvió.
  static bool tryDispatchCommand(
    BuildContext context,
    String raw, {
    WidgetRef? ref,
    bool requireNavVerbForRoutes = false,
  }) {
    final clean = normalizeSpoken(raw);
    if (clean.isEmpty) return false;

    final ytOp = NanoYouTubeCommandMatcher.tryMatch(clean);
    if (ytOp != null) {
      unawaited(VoiceActionOrchestrator.shared.execute(ytOp));
      return true;
    }

    final special = _resolveSpecialAction(clean, requireNavVerb: requireNavVerbForRoutes);
    if (special == 'buho') {
      NanoFloatingWrapper.expand();
      return true;
    }
    if (special == 'qa') {
      NanoQaReportSheet.show(context);
      return true;
    }

    final route = _resolveRouteIfIntent(
      clean,
      requireNavVerb: requireNavVerbForRoutes,
    );
    if (route != null) {
      if (route.path == '/whatsapp-web') {
        unawaited(WhatsAppWebScreen.navigateTo(context));
        return true;
      }
      route.isShellTab
          ? AppRouter.router.go(route.path)
          : NanoRoutePolicy.pushIfNotCurrent(AppRouter.router, route.path);
      return true;
    }
    return false;
  }

  static String? _resolveSpecialAction(String clean, {required bool requireNavVerb}) {
    final hasNavVerb = _navVerbPrefixRe.hasMatch(clean);
    if (requireNavVerb && !hasNavVerb) return null;
    final norm = clean
        .toLowerCase()
        .replaceFirst(_navVerbPrefixRe, '')
        .replaceFirst(RegExp(r'^(?:el|la|los|las)\s+'), '')
        .trim();
    if (const {'buho', 'búho', 'buho ai', 'búho ai', 'buho flotante'}.contains(norm)) {
      return 'buho';
    }
    if (const {'qa', 'pruebas qa', 'pruebas de qa', 'estudio qa', 'estudio qa y flujos'}.contains(norm)) {
      return 'qa';
    }
    return null;
  }

  /// Resuelve rutas de `NanoVoiceRouteCatalog` evitando falsos positivos en preguntas largas.
  static NanoVoiceRouteEntry? _resolveRouteIfIntent(
    String clean, {
    required bool requireNavVerb,
  }) {
    final hasNavVerb = _navVerbPrefixRe.hasMatch(clean);
    if (requireNavVerb && !hasNavVerb) return null;
    if (!hasNavVerb) {
      final words = clean.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
      if (words > 3 || clean.contains('?')) return null;
    }
    return NanoVoiceRouteCatalog.resolve(clean);
  }
}
