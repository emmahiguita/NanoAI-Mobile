// nano_needle_sandbox_sheet.dart — Modal Liquid Glass con el sandbox interactivo de Cactus Compute Needle.
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../browser/infrastructure/browser_security_firewall.dart';

/// Hoja modal interactiva para explorar y probar el sandbox web de Cactus Compute Needle 3.
///
/// 1. Qué hace: Carga `https://cactuscompute.com/needle#sandbox` en un WebView seguro y aislado.
/// 2. Para qué sirve: Permite evaluar tool calling on-device, schemas JSON y gramática restringida.
/// 3. Cómo funciona: Emplea [InAppWebView] con políticas de [BrowserSecurityFirewall] y presets de prueba.
/// 4. Entradas y salidas: Abre modal mediante [show], copia presets al portapapeles y permite recargar.
/// 5. Dependencias: `flutter_inappwebview`, `url_launcher` y tema activo de Nano.
/// 6. Estado modificado: Maneja progreso de carga y controlador del WebView local.
/// 7. Errores controlados: Captura fallos de carga y ofrece apertura alternativa en navegador del sistema.
/// 8. Responsabilidad arquitectónica: Capa Presentation/Models (visor de sandbox de herramientas).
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
            _buildPresetChips(scheme, isDark),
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
                      onProgressChanged: (_, p) =>
                          setState(() => _progress = p),
                      onReceivedError: (_, __, ___) =>
                          setState(() => _hasError = true),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(ColorScheme scheme, bool isDark) => Container(
    padding: const EdgeInsets.fromLTRB(16, 10, 8, 8),
    decoration: BoxDecoration(
      border: Border(
        bottom: BorderSide(
          color: isDark ? Colors.white10 : Colors.black12,
          width: 0.5,
        ),
      ),
    ),
    child: Row(
      children: [
        Icon(Icons.alt_route_rounded, size: 22, color: scheme.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Needle 3 · Cactus Compute',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurface,
                ),
              ),
              Text(
                'Sandbox On-Device Tool Calling (8–29 MB)',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 11,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          icon: const Icon(CupertinoIcons.arrow_clockwise, size: 18),
          tooltip: 'Recargar sandbox',
          onPressed: () {
            setState(() => _hasError = false);
            _webViewController?.reload();
          },
        ),
        IconButton(
          icon: const Icon(CupertinoIcons.compass, size: 18),
          tooltip: 'Abrir en navegador',
          onPressed: _openExternal,
        ),
        IconButton(
          icon: const Icon(CupertinoIcons.xmark_circle_fill, size: 22),
          tooltip: 'Cerrar',
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    ),
  );

  Widget _buildPresetChips(ColorScheme scheme, bool isDark) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    child: Row(
      children: [
        _chip('Noar Shell Tool', 'call: nano_terminal.exec(cmd="uname -a")'),
        _chip('JSON Clima', 'call: siata_weather(city="Medellin", layer="rain")'),
        _chip('Schema Extractor', 'extract: {intent: "search", query: "status"}'),
      ],
    ),
  );

  Widget _chip(String label, String payload) => Padding(
    padding: const EdgeInsets.only(right: 6),
    child: ActionChip(
      avatar: const Icon(Icons.copy_rounded, size: 14),
      label: Text(label, style: const TextStyle(fontSize: 11)),
      onPressed: () => _copyPreset(payload, label),
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
    ),
  );

  Widget _buildErrorView(ColorScheme scheme) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.wifi_off_rounded, size: 48, color: scheme.error),
          const SizedBox(height: 12),
          const Text(
            'No se pudo cargar el sandbox interactivo.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            icon: const Icon(Icons.open_in_new_rounded),
            label: const Text('Abrir en navegador externo'),
            onPressed: _openExternal,
          ),
        ],
      ),
    ),
  );
}
