// browser_owl_assistant_sheet.dart — Invocador unificado de Nano Everywhere desde el navegador.
// QUÉ: Abre el asistente interactivo Búho Nano con el contenido de la página extraído y sanitizado.
// CÓMO: Verifica el permiso en NanoSecureActionGateway, extrae el artículo mediante
//   BrowserContextExtractor y delega en NanoFloatingWrapper.expand.
// POR QUÉ: Unifica el análisis asistido de páginas protegiendo al LLM contra prompt injection.
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../chat/nano_everywhere/nano_ai_models.dart';
import '../../../chat/nano_everywhere/nano_floating_wrapper.dart';
import '../../application/browser_context_extractor.dart';
import '../../application/nano_secure_action_gateway.dart';
import '../../domain/browser_tab_model.dart';

class BrowserOwlAssistantSheet {
  const BrowserOwlAssistantSheet._();

  /// Extrae el contexto sanitizado de la pestaña activa y abre el asistente Búho.
  static Future<void> show(
    BuildContext context, {
    WidgetRef? ref,
    BrowserTabModel? tab,
    InAppWebViewController? controller,
  }) async {
    final url = tab?.url ?? '';
    final origin = Uri.tryParse(url);
    if (ref != null) {
      final eval = ref
          .read(nanoSecureActionGatewayProvider)
          .evaluateAction(toolName: 'browser.read_page', currentOrigin: origin);
      if (!eval.isAllowed) {
        NanoFloatingWrapper.expand(prompt: url, mode: NanoMode.quick);
        return;
      }
    }
    String? sanitized;
    if (controller != null && url.isNotEmpty) {
      sanitized = await BrowserContextExtractor.getSanitizedContext(
        controller: controller,
        sourceUrl: url,
        pageTitle: tab?.title ?? url,
      );
    }
    final prompt = sanitized != null && sanitized.isNotEmpty
        ? 'Analiza y resume de forma clara esta página ($url):\n\n$sanitized'
        : (url.isNotEmpty ? url : null);
    NanoFloatingWrapper.expand(prompt: prompt, mode: NanoMode.quick);
  }
}
