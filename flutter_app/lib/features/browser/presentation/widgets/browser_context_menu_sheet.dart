// browser_context_menu_sheet.dart — Menú contextual nativo por pulsación larga en enlaces e imágenes.
//
// QUÉ HACE:
// Intercepta `onLongPressHitTestResult` sobre enlaces (`<a>`), imágenes enlazadas (`<a><img></a>`)
// e imágenes sueltas (`<img>`) sin interferir con la selección de texto en campos editables.
//
// CÓMO FUNCIONA:
// Extrae `href` y `src` mediante `requestFocusNodeHref()`, valida esquemas seguros y delega
// la presentación de la hoja modal a `browser_context_menu_actions.part.dart`.
//
// POR QUÉ EXISTE:
// Completa la ergonomía móvil esencial del navegador con seguridad anti-malware (< 120 líneas).
library;

import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../application/browser_devtools_telemetry.dart';
import '../../application/browser_privacy_shield_notifier.dart';
import '../../application/browser_tab_notifier.dart';
import '../../domain/browser_privacy_shield_rules.dart';
import '../../domain/browser_service_inspector_script.dart';
import '../../domain/browser_tab_model.dart';
import '../../infrastructure/browser_security_firewall.dart';
import 'browser_dialog_helper.dart';
import 'browser_download_prompt.dart';

part 'browser_context_menu_actions.part.dart';

abstract final class BrowserContextMenuSheet {
  /// Procesa el resultado de pulsación larga del WebView y muestra acciones contextuales.
  static Future<void> handleHitTest({
    required BuildContext context,
    required WidgetRef ref,
    required BrowserTabModel tab,
    required InAppWebViewController controller,
    required InAppWebViewHitTestResult hitTest,
    required bool Function() isAlive,
  }) async {
    final type = hitTest.type;
    final extra = hitTest.extra?.trim() ?? '';
    if (type == InAppWebViewHitTestResultType.EDIT_TEXT_TYPE) {
      return;
    }

    String? linkUrl;
    String? imageUrl;

    if (type == InAppWebViewHitTestResultType.SRC_ANCHOR_TYPE) {
      linkUrl = _sanitizeActionUrl(extra);
    } else if (type == InAppWebViewHitTestResultType.IMAGE_TYPE) {
      imageUrl = _sanitizeActionUrl(extra, allowInlineData: true);
    } else if (type == InAppWebViewHitTestResultType.SRC_IMAGE_ANCHOR_TYPE) {
      imageUrl = _sanitizeActionUrl(extra, allowInlineData: true);
      final focus = await controller.requestFocusNodeHref();
      linkUrl = _sanitizeActionUrl(focus?.url?.toString() ?? '');
      imageUrl ??= _sanitizeActionUrl(focus?.src ?? '', allowInlineData: true);
    } else if (type == InAppWebViewHitTestResultType.EMAIL_TYPE && extra.isNotEmpty) {
      linkUrl = 'mailto:$extra';
    } else if (type == InAppWebViewHitTestResultType.PHONE_TYPE && extra.isNotEmpty) {
      linkUrl = 'tel:$extra';
    }

    final pageUrl = (await controller.getUrl())?.toString() ?? tab.url;
    if (!pageUrl.startsWith('http') && linkUrl == null && imageUrl == null) {
      return;
    }
    if (!context.mounted || !isAlive()) return;
    unawaited(HapticFeedback.mediumImpact());
    await _showBrowserContextMenu(
      context: context,
      ref: ref,
      tab: tab,
      controller: controller,
      pageUrl: pageUrl,
      linkUrl: linkUrl,
      imageUrl: imageUrl,
      isAlive: isAlive,
    );
  }

  static String? _sanitizeActionUrl(String raw, {bool allowInlineData = false}) {
    if (raw.isEmpty) return null;
    final uri = Uri.tryParse(raw);
    if (uri == null) return null;
    final s = uri.scheme.toLowerCase();
    if (s == 'http' || s == 'https' || s == 'mailto' || s == 'tel') return raw;
    if (allowInlineData && (s == 'blob' || s == 'data')) return raw;
    return null;
  }
}
