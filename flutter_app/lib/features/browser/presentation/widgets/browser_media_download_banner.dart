// browser_media_download_banner.dart — Banner animado Material 3 Expressive de descarga.
//
// QUÉ HACE:
// Muestra animación M3 (`LinearProgressIndicator`) mientras se descarga música/vídeo y, al
// terminar, informa la carpeta exacta (`Music/NanoAI/...`) con botones **Reproducir** y **Descargas**.
//
// CÓMO FUNCIONA:
// Usa `AnimatedSize` + `AnimatedSwitcher` sin timers propios para transicionar suavemente
// entre estado en curso, completado o error, invocando `BrowserMediaResolver.openMediaFile`.
//
// POR QUÉ EXISTE:
// Mantiene `browser_media_capture_sheet.dart` bajo `< 200` líneas (SRP).
library;

import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../application/browser_media_resolver.dart';
import 'browser_downloads_sheet.dart';

class BrowserMediaDownloadBanner extends StatelessWidget {
  const BrowserMediaDownloadBanner({
    super.key,
    required this.isDownloading,
    required this.activeTitle,
    required this.savedPath,
    required this.savedUri,
    required this.savedMime,
    required this.errorMessage,
  });

  final bool isDownloading;
  final String? activeTitle;
  final String? savedPath;
  final String? savedUri;
  final String? savedMime;
  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final visible = isDownloading || savedPath != null || errorMessage != null;
    if (!visible) return const SizedBox.shrink();

    return AnimatedSize(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      child: Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.65),
          borderRadius: BorderRadius.circular(16),
        ),
        child: isDownloading
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2.2, color: scheme.primary),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          Platform.isIOS
                              ? 'Descargando ${activeTitle ?? "archivo"} en NanoAI/Music…'
                              : 'Descargando ${activeTitle ?? "archivo"} en Music/NanoAI…',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: scheme.onSurface),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  LinearProgressIndicator(
                    minHeight: 5,
                    borderRadius: BorderRadius.circular(999),
                    color: scheme.primary,
                    backgroundColor: scheme.onSurface.withValues(alpha: 0.10),
                  ),
                ],
              )
            : errorMessage != null
                ? Row(
                    children: [
                      Icon(CupertinoIcons.exclamationmark_circle_fill, size: 18, color: scheme.error),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(errorMessage!, style: TextStyle(fontSize: 12, color: scheme.error)),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.check_circle_rounded, size: 18, color: scheme.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Guardado en $savedPath',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: scheme.onSurface),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (savedUri != null)
                            FilledButton.tonalIcon(
                              style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
                              onPressed: () => BrowserMediaResolver.openMediaFile(savedUri!, savedMime ?? 'audio/mp4'),
                              icon: Icon(Platform.isIOS ? CupertinoIcons.share : CupertinoIcons.play_fill, size: 13),
                              label: Text(Platform.isIOS ? 'Abrir / Compartir' : 'Reproducir', style: const TextStyle(fontSize: 12)),
                            ),
                          const SizedBox(width: 8),
                          TextButton.icon(
                            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                            onPressed: () {
                              Navigator.of(context).pop();
                              BrowserDownloadsSheet.show(context);
                            },
                            icon: const Icon(CupertinoIcons.arrow_down_circle, size: 14),
                            label: const Text('Ver en Descargas', style: TextStyle(fontSize: 12)),
                          ),
                        ],
                      ),
                    ],
                  ),
      ),
    );
  }
}
