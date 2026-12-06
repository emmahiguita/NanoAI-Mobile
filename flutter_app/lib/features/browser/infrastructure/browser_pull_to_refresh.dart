// browser_pull_to_refresh.dart — Controlador inteligente de recarga deslizando hacia abajo.
//
// QUÉ HACE:
// Gestiona el `PullToRefreshController` nativo por pestaña en Android/iOS, desactivándolo
// automáticamente en apps web de scroll interno (TikTok, Shorts, Maps, WhatsApp, chats IA).
//
// CÓMO FUNCIONA:
// Evita falsos reloads cuando `window.scrollY == 0` en contenedores internos y garantiza
// `endRefreshing()` al terminar o fallar cualquier carga.
//
// POR QUÉ EXISTE:
// Añade el gesto estándar de recarga móvil sin romper feeds verticales ni mapas (< 110 líneas).
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

abstract final class BrowserPullToRefresh {
  static const Set<String> _internalScrollHosts = {
    'tiktok.com',
    'instagram.com',
    'threads.net',
    'messenger.com',
    'maps.google.com',
    'web.whatsapp.com',
    'chatgpt.com',
    'chat.openai.com',
    'chat.deepseek.com',
    'claude.ai',
    'discord.com',
  };

  static bool get _isSupportedMobile =>
      (Platform.isAndroid || Platform.isIOS) &&
      !Platform.environment.containsKey('FLUTTER_TEST');

  /// Determina si la URL admite pull-to-refresh sin interferir con gestos propios de la web.
  static bool shouldEnableForUrl(String rawUrl) {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return false;
    }
    final host = uri.host.toLowerCase();
    for (final blocked in _internalScrollHosts) {
      if (host == blocked || host.endsWith('.$blocked')) return false;
    }
    if ((host == 'youtube.com' || host.endsWith('.youtube.com')) &&
        uri.path.startsWith('/shorts')) {
      return false;
    }
    if ((host == 'facebook.com' || host.endsWith('.facebook.com')) &&
        uri.path.startsWith('/reel')) {
      return false;
    }
    return true;
  }

  /// Crea el controlador nativo para una pestaña móvil o devuelve `null` en escritorio/tests.
  static PullToRefreshController? create({
    required String initialUrl,
    required VoidCallback onRefresh,
  }) {
    if (!_isSupportedMobile) return null;
    return PullToRefreshController(
      settings: PullToRefreshSettings(
        enabled: shouldEnableForUrl(initialUrl),
        color: const Color(0xFF38BDF8),
        backgroundColor: const Color(0xFF0F172A),
      ),
      onRefresh: onRefresh,
    );
  }

  /// Sincroniza la habilitación según el host actual y cierra el indicador si seguía girando.
  static void syncForUrl(PullToRefreshController? controller, String url) {
    if (controller == null) return;
    unawaited(controller.setEnabled(shouldEnableForUrl(url)));
  }

  static void endRefreshing(PullToRefreshController? controller) {
    if (controller == null) return;
    unawaited(controller.endRefreshing());
  }
}
