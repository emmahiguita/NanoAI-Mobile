// browser_media_capture_sheet.dart — Hoja pequeña para descargar el media de la página actual.
//
// QUÉ HACE:
// Muestra los video/audio/fotos detectados por `BrowserMediaCapture` y lanza la descarga
// verificada existente (`BrowserDownloadPrompt`) con firewall, SHA-256 y guardado en Descargas.
//
// CÓMO FUNCIONA:
// Escanea al abrir, lista candidatos con icono y permite descargar uno. Reutiliza las mismas
// políticas de seguridad del menú contextual sin duplicar lógica ni abrir nuevas redes.
//
// POR QUÉ EXISTE:
// Da un acceso directo y pequeño al media en curso sin recargar ni alterar la página (< 199 líneas).

library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/browser_media_capture.dart';
import '../../application/browser_media_resolver.dart';
import '../../application/browser_privacy_shield_notifier.dart';
import '../../domain/browser_privacy_shield_rules.dart';
import '../../domain/browser_tab_model.dart';
import '../../infrastructure/browser_security_firewall.dart';
import 'browser_download_prompt.dart';

part 'browser_media_capture_sheet_view.part.dart';

/// Hoja modal de captura de media de la pestaña activa.
class BrowserMediaCaptureSheet extends ConsumerStatefulWidget {
  const BrowserMediaCaptureSheet({
    super.key,
    required this.controller,
    required this.tab,
  });

  final InAppWebViewController controller;
  final BrowserTabModel tab;

  /// Abre la hoja sobre el menú; escanea la página vigente y no recarga nada.
  static Future<void> show({
    required BuildContext context,
    required InAppWebViewController controller,
    required BrowserTabModel tab,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => BrowserMediaCaptureSheet(controller: controller, tab: tab),
    );
  }

  @override
  ConsumerState<BrowserMediaCaptureSheet> createState() =>
      _BrowserMediaCaptureSheetState();
}

class _BrowserMediaCaptureSheetState
    extends ConsumerState<BrowserMediaCaptureSheet> {
  List<BrowserMediaCandidate> _items = const [];
  bool _loading = true;
  bool _busy = false;
  bool _resolving = false;

  @override
  void initState() {
    super.initState();
    _scan();
  }

  /// Ejecuta el escaneo y actualiza la lista sin arrojar si la pestaña se cierra.
  Future<void> _scan() async {
    final items = await BrowserMediaCapture.scan(widget.controller);
    if (!mounted) return;
    setState(() {
      _items = items;
      _loading = false;
    });
  }

  /// Aplica el firewall y los escudos antes de permitir cada descarga.
  bool _allows(Uri target) {
    if (!BrowserSecurityFirewall.evaluateUri(target).isAllowed) return false;
    final shield = ref.read(browserPrivacyShieldProvider);
    return !shield.shieldEnabled ||
        !BrowserPrivacyShieldRules.shouldBlockUrl(
          target,
          allowlistedHosts: shield.allowlistedHosts,
        );
  }

  /// Delega en el flujo verificado existente, manteniendo la hoja montada.
  Future<void> _download(BrowserMediaCandidate candidate) async {
    if (_busy) return;
    setState(() => _busy = true);
    final page = Uri.tryParse(widget.tab.url);
    final uri = Uri.tryParse(candidate.url);
    try {
      await BrowserDownloadPrompt.show(
        context: context,
        ref: ref,
        controller: widget.controller,
        request: DownloadStartRequest(
          url: WebUri(candidate.url),
          contentLength: -1,
          mimeType: uri == null ? null : BrowserMediaCapture.mimeForUri(uri),
          suggestedFilename: BrowserMediaCapture.suggestedName(candidate, page),
        ),
        page: page,
        useBrowserCookies: !widget.tab.hasIsolatedProfile,
        isAlive: () => mounted,
        allows: _allows,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(CupertinoIcons.arrow_down_circle, size: 20,
                    color: colors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Descargar media de esta página',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  tooltip: 'Cerrar',
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(CupertinoIcons.xmark, size: 19),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              'Video, audio o foto detectados aquí. Nano verifica el archivo antes de guardarlo.',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: 10),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 26),
                child: Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              )
            else if (_items.isEmpty)
              _emptyState(theme)
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 420),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _items.length,
                  separatorBuilder: (_, __) => Divider(
                    height: 1,
                    color: colors.outlineVariant.withValues(alpha: 0.25),
                  ),
                  itemBuilder: (context, index) => _tile(theme, _items[index]),
                ),
              ),
            _resolveButton(theme),
          ],
        ),
      ),
    );
  }
}
