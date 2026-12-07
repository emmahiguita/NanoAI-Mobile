import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../domain/browser_tab_model.dart';
import 'browser_credential_save_banner.dart';
import 'browser_error_view.dart';
import 'browser_zoom_badge_overlay.dart';

/// Dibuja estados sobre la página sin poseer ni recrear la WebView.
///
/// QUÉ HACE:
/// - Muestra barra de progreso, vista de error, banner de credenciales, insignia de zoom
///   y aviso de recuperación cuando `WebViewRenderProcessClient` reporta un renderer bloqueado.
class BrowserWebViewOverlays extends StatelessWidget {
  const BrowserWebViewOverlays({
    super.key,
    required this.tab,
    required this.accentColor,
    required this.showSaveBanner,
    required this.pendingDomain,
    required this.pendingUser,
    required this.zoomBadge,
    required this.onRetry,
    required this.onNavigate,
    required this.onSaveCredential,
    required this.onDismissCredential,
    required this.showProgress,
    this.progressListenable,
    this.onRestartRenderer,
  });

  final BrowserTabModel tab;
  final Color accentColor;
  final bool showSaveBanner;
  final String? pendingDomain;
  final String? pendingUser;
  final ValueListenable<int?> zoomBadge;
  final ValueListenable<double>? progressListenable;
  final VoidCallback onRetry;
  final VoidCallback? onRestartRenderer;
  final ValueChanged<String>? onNavigate;
  final VoidCallback onSaveCredential;
  final VoidCallback onDismissCredential;
  final bool showProgress;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (showProgress && tab.isLoading && !tab.hasError)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: ValueListenableBuilder<double>(
                valueListenable: progressListenable ?? AlwaysStoppedAnimation(tab.progress),
                builder: (context, liveProgress, _) => TweenAnimationBuilder<double>(
                  tween: Tween<double>(
                    begin: 0.08,
                    end: liveProgress.isFinite
                        ? liveProgress.clamp(0.08, 1.0).toDouble()
                        : 0.15,
                  ),
                  duration: const Duration(milliseconds: 160),
                  curve: Curves.easeOutCubic,
                  builder: (context, animatedProgress, _) => LinearProgressIndicator(
                    value: animatedProgress,
                    minHeight: 2.5,
                    backgroundColor: Colors.transparent,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
              ),
            ),
          ),
        if (tab.hasError)
          BrowserErrorView(
            url: tab.url,
            errorMessage: tab.errorMessage,
            errorCode: tab.errorCode,
            onRetry: onRetry,
            onNavigate: (url) => onNavigate?.call(url),
            onGoHome: () => onNavigate?.call('https://www.google.com'),
          ),
        if (tab.isRendererUnresponsive && !tab.hasError)
          Positioned(
            top: 8,
            left: 10,
            right: 10,
            child: Material(
              elevation: 4,
              borderRadius: BorderRadius.circular(14),
              color: scheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    Icon(
                      CupertinoIcons.exclamationmark_triangle_fill,
                      size: 18,
                      color: scheme.onErrorContainer,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Esta pestaña no responde',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: scheme.onErrorContainer,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: onRestartRenderer ?? onRetry,
                      child: const Text('Reiniciar'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (showSaveBanner && pendingDomain != null)
          Positioned(
            top: 4,
            left: 8,
            right: 8,
            child: BrowserCredentialSaveBanner(
              domain: pendingDomain!,
              username: pendingUser ?? '',
              onSave: onSaveCredential,
              onDismiss: onDismissCredential,
            ),
          ),
        ValueListenableBuilder<int?>(
          valueListenable: zoomBadge,
          builder: (_, percent, _) => BrowserZoomBadgeOverlay(
            visible: percent != null,
            scale: (percent ?? 100) / 100,
            accentColor: accentColor,
          ),
        ),
      ],
    );
  }
}
