// browser_downloads_sheet.dart — Hoja modal Material 3 Expressive del Gestor de Descargas de Nano.
//
// QUÉ HACE:
// Muestra en tiempo real las descargas en curso, completadas y fallidas con verificación SHA-256,
// riesgo evaluado y acciones para abrir/compartir, copiar origen o limpiar el historial.
//
// CÓMO FUNCIONA:
// Escucha reactivamente `browserDownloadsProvider`, adapta colores a `Theme.of(context).colorScheme`
// (modo claro/oscuro) y delega cada tarjeta individual a `browser_download_tile.part.dart`.
//
// POR QUÉ EXISTE:
// Permite gestionar archivos descargados con contraste accesible Material 3 Expressive (< 199 líneas).
library;

import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../application/browser_downloads_notifier.dart';
import '../../infrastructure/browser_download_guard.dart';
import 'browser_dialog_helper.dart';

part 'browser_download_tile.part.dart';

class BrowserDownloadsSheet extends ConsumerWidget {
  const BrowserDownloadsSheet({super.key});

  static Future<void> show(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: scheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => const FractionallySizedBox(
        heightFactor: 0.76,
        child: BrowserDownloadsSheet(),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final items = ref.watch(browserDownloadsProvider);
    final hasFinished = items.any((i) => i.status != BrowserDownloadStatus.downloading);

    return SafeArea(
      top: false,
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              color: scheme.outlineVariant,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
            child: Row(
              children: [
                Icon(CupertinoIcons.arrow_down_circle_fill, color: scheme.primary, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Descargas verificadas',
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (hasFinished)
                  TextButton.icon(
                    onPressed: () => ref.read(browserDownloadsProvider.notifier).clearFinished(),
                    icon: Icon(CupertinoIcons.trash, size: 15, color: scheme.onSurfaceVariant),
                    label: Text(
                      'Limpiar lista',
                      style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
                    ),
                  ),
                IconButton(
                  tooltip: 'Cerrar descargas',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, color: scheme.onSurfaceVariant, size: 20),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: scheme.outlineVariant.withValues(alpha: 0.4)),
          Expanded(
            child: items.isEmpty
                ? const _EmptyDownloadsView()
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (ctx, index) => _BrowserDownloadTile(record: items[index]),
                  ),
          ),
        ],
      ),
    );
  }
}

class _EmptyDownloadsView extends StatelessWidget {
  const _EmptyDownloadsView();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(CupertinoIcons.tray_arrow_down, color: scheme.outlineVariant, size: 44),
            const SizedBox(height: 12),
            Text(
              'Aún no hay descargas registradas',
              style: TextStyle(color: scheme.onSurface, fontSize: 14.5, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Text(
              'Los archivos HTTP, HTTPS, blob: y data: inspeccionados por Nano Download Guard aparecerán aquí.',
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
            ),
          ],
        ),
      ),
    );
  }
}
