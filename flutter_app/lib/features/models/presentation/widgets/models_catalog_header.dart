// Cabecera del catálogo con selector de motor y acciones ajustadas al ancho.
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/services/remote_inference_config.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/navigation/nano_drawer_header.dart';
import '../../application/models_provider.dart';
import 'hugging_face_model_import_dialog.dart';
import 'remote_inference_dialog.dart';

part 'models_catalog_engine_button.part.dart';

/// Conserva el título, el motor y todas las acciones al reservar espacio para el drawer.
class ModelsCatalogHeader extends ConsumerWidget {
  const ModelsCatalogHeader({
    super.key,
    this.onOpenBenchmark,
    this.onRefreshCatalog,
  });

  final VoidCallback? onOpenBenchmark;
  final VoidCallback? onRefreshCatalog;

  /// Usa el ancho que recibe del drawer. En estrecho, las acciones bajan a su propia línea.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = NanoThemeExtension.of(context).colors;
    final scheme = Theme.of(context).colorScheme;
    final remoteConfig = ref.watch(remoteInferenceConfigProvider);
    final titleSpan = TextSpan(
      style: TextStyle(
        fontFamily: 'Inter',
        fontSize: 22,
        fontWeight: FontWeight.w800,
        height: 1.15,
        letterSpacing: -0.45,
        color: colors.onSurface,
      ),
      children: [
        const TextSpan(text: 'Nano '),
        TextSpan(
          text: 'Modelos',
          style: TextStyle(color: colors.accent),
        ),
      ],
    );
    final title = Text.rich(
      titleSpan,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
    final engine = _ModelsEngineButton(
      label: remoteConfig.targetLabel,
      remote: remoteConfig.isRemote,
      onTap: () => showRemoteInferenceSheet(context),
    );
    final titleWidth = _headerTextWidth(context, titleSpan);
    final engineWidth = _ModelsEngineButton.minimumWidth(
      context,
      remoteConfig.targetLabel,
    );
    final brand = Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [title, engine],
    );
    final actions = [
      if (onOpenBenchmark case final benchmark?)
        _HeaderPillAction(
          icon: CupertinoIcons.speedometer,
          tooltip: 'Comparar rendimiento',
          scheme: scheme,
          onTap: benchmark,
        ),
      if (onRefreshCatalog case final refresh?)
        _HeaderPillAction(
          icon: CupertinoIcons.arrow_clockwise,
          tooltip: 'Actualizar catálogo',
          scheme: scheme,
          onTap: refresh,
        ),
      _HeaderPillAction(
        icon: CupertinoIcons.link,
        tooltip: 'Importar modelo',
        scheme: scheme,
        onTap: () => _importModel(context, ref),
      ),
    ];

    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      child: NanoDrawerHeader(
        child: LayoutBuilder(
          builder: (context, constraints) {
            const gap = 6.0;
            final available =
                constraints.maxWidth -
                gap -
                _HeaderPillAction.size * actions.length;
            if (available < titleWidth) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  brand,
                  Wrap(alignment: WrapAlignment.end, children: actions),
                ],
              );
            }
            if (available < engineWidth) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: title),
                      const SizedBox(width: gap),
                      ...actions,
                    ],
                  ),
                  const SizedBox(height: gap),
                  engine,
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: brand),
                const SizedBox(width: gap),
                ...actions,
              ],
            );
          },
        ),
      ),
    );
  }

  /// Abre el importador con el proveedor del catálogo y confirma el modelo añadido.
  Future<void> _importModel(BuildContext context, WidgetRef ref) async {
    final imported = await showHuggingFaceModelImportDialog(
      context: context,
      notifier: ref.read(modelsProvider.notifier),
    );
    if (!context.mounted || imported == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${imported.name} importado en modelos locales.')),
    );
  }
}

class _HeaderPillAction extends StatelessWidget {
  const _HeaderPillAction({
    required this.icon,
    required this.tooltip,
    required this.scheme,
    required this.onTap,
  });

  static const double size = 38;
  final IconData icon;
  final String tooltip;
  final ColorScheme scheme;
  final VoidCallback onTap;

  /// Usa un tamaño compartido con la cabecera para medir las acciones.
  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: InkResponse(
      onTap: onTap,
      radius: 20,
      child: SizedBox.square(
        dimension: size,
        child: Center(child: Icon(icon, size: 21, color: scheme.onSurface)),
      ),
    ),
  );
}
