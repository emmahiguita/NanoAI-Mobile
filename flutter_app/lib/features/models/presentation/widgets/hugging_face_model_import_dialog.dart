/// Diálogo unificado M3 Expressive para importar por enlace o explorar modelos en Hugging Face.
///
/// QUÉ HACE: Permite pegar un enlace (`.gguf` / `.litertlm`) o explorar modelos en vivo,
/// validando checksum y compatibilidad estimada con la RAM real antes de descargar.
/// CÓMO FUNCIONA: Usa `SegmentedButton` compacto, campo `filled` + `FilledButton.tonalIcon`,
/// barra M3 redondeada y acciones alineadas con contraste WCAG en estado deshabilitado (< 190L).
/// POR QUÉ EXISTE: Elimina saltos de línea, botones apilados y contraste roto en modo claro/oscuro.
library;

import 'package:flutter/material.dart';

import '../../../../core/performance/nano_device_performance_tier.dart';
import '../../../../core/theme/nano_icons.dart';
import '../../application/models_notifier.dart';
import '../../data/hugging_face_gguf_import_service.dart';
import '../../domain/detected_model.dart';
import 'hugging_face_discover_section.dart';

Future<DetectedModel?> showHuggingFaceModelImportDialog({
  required BuildContext context,
  required ModelsNotifier notifier,
}) {
  final urlController = TextEditingController();
  var candidates = <HuggingFaceGgufArtifact>[];
  HuggingFaceGgufArtifact? selected;
  var discoverMode = false;
  var busy = false;
  var progress = 0.0;
  String? error;

  Future<void> inspect(BuildContext ctx, StateSetter setState, String rawUrl) async {
    urlController.text = rawUrl;
    setState(() { discoverMode = false; busy = true; error = null; candidates = []; selected = null; });
    try {
      final found = await notifier.inspectHuggingFaceLink(rawUrl);
      if (!ctx.mounted) return;
      setState(() { candidates = found; selected = found.first; });
    } catch (exception) {
      if (ctx.mounted) setState(() => error = '$exception');
    } finally {
      if (ctx.mounted) setState(() => busy = false);
    }
  }

  return showDialog<DetectedModel>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) {
        final scheme = Theme.of(context).colorScheme;
        final canDownload = !busy && !discoverMode && selected != null;
        return AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          title: const Text('Modelos de Hugging Face', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedButton<bool>(
                    showSelectedIcon: false,
                    style: const ButtonStyle(visualDensity: VisualDensity.compact),
                    segments: const [
                      ButtonSegment(value: false, icon: Icon(NanoIcons.link, size: 15), label: Text('Enlace', maxLines: 1)),
                      ButtonSegment(value: true, icon: Icon(NanoIcons.explore, size: 15), label: Text('Explorar', maxLines: 1)),
                    ],
                    selected: {discoverMode},
                    onSelectionChanged: busy ? null : (s) => setState(() { discoverMode = s.first; error = null; }),
                  ),
                  const SizedBox(height: 12),
                  if (discoverMode)
                    HuggingFaceDiscoverSection(
                      busy: busy,
                      onPickRepo: (url) => inspect(context, setState, url),
                      onCatalogSynced: notifier.refreshCatalogAndStorage,
                    )
                  else ...[
                    Text(
                      'Pega un enlace de Hugging Face (.gguf o .litertlm). Nano verifica checksum y compatibilidad de RAM.',
                      style: TextStyle(fontSize: 12, height: 1.35, color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: urlController,
                      enabled: !busy,
                      keyboardType: TextInputType.url,
                      textInputAction: TextInputAction.done,
                      autocorrect: false,
                      decoration: InputDecoration(
                        labelText: 'Enlace de Hugging Face',
                        hintText: 'https://huggingface.co/usuario/modelo',
                        prefixIcon: const Icon(NanoIcons.link, size: 18),
                        isDense: true,
                        filled: true,
                        fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                    const SizedBox(height: 10),
                    FilledButton.tonalIcon(
                      onPressed: busy ? null : () => inspect(context, setState, urlController.text),
                      icon: const Icon(NanoIcons.search, size: 17),
                      label: const Text('Buscar archivos compatibles'),
                    ),
                  ],
                  if (!discoverMode && candidates.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    DropdownButtonFormField<HuggingFaceGgufArtifact>(
                      initialValue: selected,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Archivo (.gguf / .litertlm)',
                        isDense: true,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      items: [
                        for (final a in candidates)
                          DropdownMenuItem(
                            value: a,
                            child: Text(
                              '${a.filePath} · ${_formatSize(a.sizeBytes)} · ${_ramBadge(a.sizeBytes)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                      ],
                      onChanged: busy ? null : (a) => setState(() => selected = a),
                    ),
                  ],
                  if (busy && (selected != null || !discoverMode)) ...[
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(value: progress > 0 ? progress : null, minHeight: 6),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      progress > 0 ? 'Descargando ${(progress * 100).round()}%' : 'Consultando Hugging Face…',
                      style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                    ),
                  ],
                  if (error != null) ...[
                    const SizedBox(height: 10),
                    Text(error!, style: TextStyle(color: scheme.error, fontSize: 12)),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(onPressed: busy ? null : () => Navigator.pop(dialogContext), child: const Text('Cancelar')),
                const SizedBox(width: 8),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    disabledBackgroundColor: scheme.surfaceContainerHighest,
                    disabledForegroundColor: scheme.onSurface.withValues(alpha: 0.45),
                  ),
                  onPressed: !canDownload ? null : () async {
                    setState(() { busy = true; progress = 0; error = null; });
                    try {
                      final model = await notifier.importHuggingFaceArtifact(
                        selected!,
                        onProgress: (v) { if (context.mounted) setState(() => progress = v); },
                      );
                      if (dialogContext.mounted) Navigator.pop(dialogContext, model);
                    } catch (exception) {
                      if (context.mounted) setState(() { busy = false; error = '$exception'; });
                    }
                  },
                  icon: const Icon(NanoIcons.download, size: 17),
                  label: const Text('Descargar'),
                ),
              ],
            ),
          ],
        );
      },
    ),
  ).whenComplete(urlController.dispose);
}

String _ramBadge(int bytes) {
  if (bytes < 0) return 'RAM ?';
  final est = (bytes / (1024 * 1024 * 1024)) * 1.45;
  final t = NanoDevicePerformanceTier.instance;
  final maxSafe = t.isExtremeLowRam ? 1.0 : (t.isLowRam ? 1.6 : 2.5);
  return est <= maxSafe * 0.75 ? 'Apto' : (est <= maxSafe ? 'Ajustado' : 'Excede RAM');
}

String _formatSize(int bytes) => bytes < 0
    ? 'tamaño desconocido'
    : (bytes >= 1024 * 1024 * 1024
        ? '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB'
        : '${(bytes / (1024 * 1024)).toStringAsFixed(0)} MB');
