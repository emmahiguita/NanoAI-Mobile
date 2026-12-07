// nano_needle_sandbox_sheet.dart — Modal Liquid Glass con el sandbox interactivo de Cactus Compute Needle.
// QUÉ HACE: Carga `https://cactuscompute.com/needle#sandbox` en un WebView seguro y aislado.
// CÓMO FUNCIONA: Emplea [InAppWebView] con políticas de [BrowserSecurityFirewall] y delega el chrome visual.
// POR QUÉ EXISTE: Permite evaluar tool calling on-device en la capa Presentation/Models (< 200 líneas).
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../browser/infrastructure/browser_security_firewall.dart';

part 'nano_needle_sandbox_chrome.part.dart';

/// Hoja modal interactiva para explorar y probar el sandbox web de Cactus Compute Needle 3.
class NanoNeedleSandboxSheet extends StatefulWidget {
  const NanoNeedleSandboxSheet({super.key});

  static const String sandboxUrl = 'https://cactuscompute.com/needle#sandbox';

  /// Muestra la hoja modal del sandbox con esquinas Liquid Glass.
  static Future<void> show(BuildContext context) {
    HapticFeedback.selectionClick();
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const NanoNeedleSandboxSheet(),
    );
  }

  @override
  State<NanoNeedleSandboxSheet> createState() => _NanoNeedleSandboxSheetState();
}

class _NanoNeedleSandboxSheetState extends State<NanoNeedleSandboxSheet> {
  InAppWebViewController? _webViewController;
  int _progress = 0;
  bool _hasError = false;

  void _setError(bool value) {
    if (mounted) setState(() => _hasError = value);
  }

  /// Copia un preset de prueba al portapapeles y notifica mediante SnackBar.
  void _copyPreset(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.lightImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Preset "$label" copiado al portapapeles.'),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  /// Abre la dirección del sandbox en el navegador externo del sistema operativo.
  Future<void> _openExternal() async {
    final uri = Uri.parse(NanoNeedleSandboxSheet.sandboxUrl);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final size = MediaQuery.sizeOf(context);

    return Container(
      height: size.height * 0.88,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF101720) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.40 : 0.15),
            blurRadius: 28,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: Column(
          children: [
            _buildHeader(scheme, isDark),
            if (_progress > 0 && _progress < 100)
              LinearProgressIndicator(
                value: _progress / 100.0,
                minHeight: 2,
                color: scheme.primary,
                backgroundColor: scheme.surfaceContainerHighest,
              ),
            _buildPresetChips(),
            Expanded(
              child: _hasError
                  ? _buildErrorView(scheme)
                  : InAppWebView(
                      initialUrlRequest: URLRequest(
                        url: WebUri(NanoNeedleSandboxSheet.sandboxUrl),
                      ),
                      initialSettings:
                          BrowserSecurityFirewall.createWebViewSettings(),
                      onWebViewCreated: (c) => _webViewController = c,
                      onProgressChanged: (_, p) {
                        if (mounted) setState(() => _progress = p);
                      },
                      onReceivedError: (_, _, _) => _setError(true),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
