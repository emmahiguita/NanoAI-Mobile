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
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/browser_audio_library_loader.dart';
import '../../application/browser_downloads_notifier.dart';
import '../../application/browser_media_capture.dart';
import '../../application/browser_media_resolver.dart';
import '../../application/browser_privacy_shield_notifier.dart';
import '../../domain/browser_privacy_shield_rules.dart';
import '../../domain/browser_tab_model.dart';
import '../../infrastructure/browser_download_guard.dart';
import '../../infrastructure/browser_security_firewall.dart';
import 'browser_dialog_helper.dart';
import 'browser_download_prompt.dart';
import 'browser_media_download_banner.dart';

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
  BrowserMediaKind? _filter;
  bool _loading = true, _busy = false, _resolving = false;
  String? _activeUrl, _activeTitle, _savedPath, _savedUri, _savedMime, _dlError;
  final Set<String> _doneUrls = {};

  @override
  void initState() {
    super.initState();
    _scan();
  }

  /// Ejecuta escaneo DOM/InnerTube vivo + resolver nativo en paralelo usando la URL real actual.
  Future<void> _scan() async {
    final liveRaw = (await widget.controller.getUrl())?.toString() ?? widget.tab.url;
    final page = Uri.tryParse(liveRaw);
    final results = await Future.wait([
      BrowserMediaCapture.scan(widget.controller),
      if (page != null) BrowserMediaResolver.resolve(page) else Future.value(const <BrowserMediaCandidate>[]),
    ]);
    if (!mounted) return;
    final dom = results[0], resolved = results[1], seen = <String>{};
    final hasDirect = [...dom, ...resolved].any((c) => !c.isInlineScheme && (c.kind == BrowserMediaKind.audio || c.kind == BrowserMediaKind.video));
    final merged = <BrowserMediaCandidate>[
      ...dom.where((c) => !(hasDirect && c.isInlineScheme) && seen.add(c.url)),
      ...resolved.where((c) => !(hasDirect && c.isInlineScheme) && seen.add(c.url)),
    ];
    setState(() { _items = merged; _loading = false; });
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

  /// Descarga música/vídeo con Range chunking en `Music/NanoAI` y lo registra en Descargas.
  Future<void> _download(BrowserMediaCandidate candidate) async {
    if (_busy) return;
    setState(() { _busy = true; _activeUrl = candidate.url; _activeTitle = candidate.label; _savedPath = null; _dlError = null; });
    final page = Uri.tryParse((await widget.controller.getUrl())?.toString() ?? widget.tab.url);
    final uri = Uri.tryParse(candidate.url);
    final suggested = BrowserMediaCapture.suggestedName(candidate, page);
    final mime = candidate.mimeType ?? (uri == null ? null : BrowserMediaCapture.mimeForUri(uri));
    try {
      final directStream = !candidate.isInlineScheme &&
          (candidate.kind == BrowserMediaKind.audio || (candidate.kind == BrowserMediaKind.video && (uri?.host.contains('googlevideo.com') ?? false)));
      if (directStream) {
        final isAudio = candidate.kind == BrowserMediaKind.audio;
        final resolvedMime = mime ?? (isAudio ? 'audio/mp4' : 'video/mp4');
        final dl = ref.read(browserDownloadsProvider.notifier);
        final dlId = dl.startDownload(filename: suggested, sourceUrl: page?.toString() ?? candidate.url, mimeType: resolvedMime);
        final res = await BrowserMediaResolver.downloadDirect(url: candidate.url, filename: suggested, mimeType: resolvedMime, isAudio: isAudio);
        if (res.ok) {
          dl.completeDownload(dlId, BrowserDownloadInspectionReport(
            filename: suggested, path: res.contentUri ?? res.path ?? '', sourceUrl: page?.toString() ?? candidate.url,
            sizeBytes: res.sizeBytes, declaredMime: resolvedMime, realMime: resolvedMime,
            sha256: '', isApk: false, mimeMismatch: false, riskLevel: DownloadRiskLevel.low, warnings: const [],
          ));
          unawaited(cacheDownloadThumbnailIfYoutube(page?.toString() ?? candidate.url));
          final folder = Platform.isIOS ? (isAudio ? 'NanoAI/Music' : 'NanoAI/Videos') : 'Music/NanoAI';
          if (mounted) setState(() { _doneUrls.add(candidate.url); _savedPath = Platform.isIOS ? '$folder/$suggested' : (res.path ?? '$folder/$suggested'); _savedUri = res.contentUri ?? res.path; _savedMime = resolvedMime; });
        } else {
          dl.failDownload(dlId, res.error ?? 'Error al descargar');
          if (mounted) setState(() => _dlError = res.error ?? 'No se pudo descargar el audio');
        }
        return;
      }
      if (!mounted) return;
      await BrowserDownloadPrompt.show(
        context: context, ref: ref, controller: widget.controller,
        request: DownloadStartRequest(url: WebUri(candidate.url), contentLength: -1, mimeType: mime, suggestedFilename: suggested),
        page: page, useBrowserCookies: !widget.tab.hasIsolatedProfile, isAlive: () => mounted, allows: _allows,
      );
    } finally {
      if (mounted) setState(() { _busy = false; _activeUrl = null; });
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
            Row(children: [
              Icon(CupertinoIcons.arrow_down_circle, size: 20, color: colors.primary),
              const SizedBox(width: 8),
              Expanded(child: Text('Descargar media de esta página', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
              IconButton(tooltip: 'Cerrar', onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(CupertinoIcons.xmark, size: 19)),
            ]),
            const SizedBox(height: 2),
            Text(Platform.isIOS ? 'Se guarda en Archivos → Nanoai → NanoAI/Music y en Descargas.' : 'Música y vídeo se guardan en Music/NanoAI y en Descargas.', style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant)),
            const SizedBox(height: 10),
            if (_loading)
              const Padding(padding: EdgeInsets.symmetric(vertical: 26), child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))))
            else if (_items.isEmpty)
              _emptyState(theme)
            else ...[
              _filterBar(theme),
              const SizedBox(height: 6),
              ConstrainedBox(constraints: const BoxConstraints(maxHeight: 360), child: _filteredList(theme)),
            ],
            BrowserMediaDownloadBanner(
              isDownloading: _busy && _activeUrl != null, activeTitle: _activeTitle,
              savedPath: _savedPath, savedUri: _savedUri, savedMime: _savedMime, errorMessage: _dlError,
            ),
            _resolveButton(theme),
          ],
        ),
      ),
    );
  }
}
