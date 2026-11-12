import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../domain/browser_tab_model.dart';
import 'browser_credential_save_banner.dart';
import 'browser_error_view.dart';
import 'browser_site_theme.dart';
import 'browser_zoom_badge_overlay.dart';

/// Dibuja estados sobre la página sin poseer ni recrear la WebView.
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
    this.cachedScreenshot,
  });

  final BrowserTabModel tab;
  final Color accentColor;
  final bool showSaveBanner;
  final String? pendingDomain;
  final String? pendingUser;
  final ValueListenable<int?> zoomBadge;
  final VoidCallback onRetry;
  final ValueChanged<String>? onNavigate;
  final VoidCallback onSaveCredential;
  final VoidCallback onDismissCredential;
  final Uint8List? cachedScreenshot;

  /// Cada capa aparece solo cuando su estado real la requiere.
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (tab.isLoading && cachedScreenshot != null)
          IgnorePointer(
            child: AnimatedOpacity(
              opacity: (1.0 - tab.progress).clamp(0.0, 1.0),
              duration: const Duration(milliseconds: 240),
              child: Image.memory(
                cachedScreenshot!,
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                gaplessPlayback: true,
              ),
            ),
          )
        else if (tab.isLoading &&
            cachedScreenshot == null &&
            tab.progress < 0.25)
          IgnorePointer(
            child: Container(
              color: isDark ? const Color(0xFF0F172A) : Colors.white,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    BrowserSiteTheme.buildFavicon(tab.url, size: 40),
                    const SizedBox(height: 12),
                    Text(
                      tab.displayHost,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: isDark ? Colors.white70 : Colors.black87,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (tab.isLoading && tab.progress < 1)
          Align(
            alignment: Alignment.topCenter,
            child: LinearProgressIndicator(
              value: tab.progress,
              minHeight: 2,
              backgroundColor: Colors.transparent,
              color: accentColor,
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
