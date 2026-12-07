// models_list_section.dart — Lista categorizada de modelos neurales con renderizado perezoso.
// QUÉ HACE: Construye secciones agrupadas por categoría mediante SliverList.builder.
// CÓMO FUNCIONA: Aplana encabezados e ítems en filas ligeras para instanciar solo tarjetas visibles.
// POR QUÉ: Elimina jank al desplazar el catálogo en móvil y mantiene < 199 líneas.
library;

import 'package:flutter/cupertino.dart';
import '../../../../core/services/whisper_stt_service.dart';
import '../../application/models_notifier.dart';
import 'model_action_components.dart';
import 'model_delete_confirmation.dart';
import 'model_perspective_card.dart';
import 'model_screen_helpers.dart';
import 'models_section_divider.dart';

part 'models_list_rows.part.dart';

/// Lista perezosa de modelos agrupados por estado de instalación y categoría funcional.
class ModelsListSection extends StatelessWidget {
  final List<UnifiedModelItem> items;
  final String chatModel;
  final String activeFilter;
  final String? loadingDetectedUri;
  final ModelsNotifier notifier;
  final ValueChanged<UnifiedModelItem> onShowDetails;

  const ModelsListSection({
    super.key,
    required this.items,
    required this.chatModel,
    required this.activeFilter,
    this.loadingDetectedUri,
    required this.notifier,
    required this.onShowDetails,
  });

  /// Construye un Sliver perezoso; oculta el conteo cuando la navegación ya lo muestra.
  static Widget buildSliver({
    required List<UnifiedModelItem> items,
    required String chatModel,
    required String activeFilter,
    String? loadingDetectedUri,
    bool showGroupCounts = true,
    required ModelsNotifier notifier,
    required ValueChanged<UnifiedModelItem> onShowDetails,
  }) {
    if (items.isEmpty) {
      return SliverToBoxAdapter(
        child: IosEmptyState(
          title: 'Sin resultados',
          subtitle: 'No hay modelos que coincidan con tu búsqueda.',
          icon: CupertinoIcons.sparkles,
          actionLabel: 'Escanear almacenamiento',
          onAction: () => notifier.scanStorageAll(),
        ),
      );
    }
    final rows = _flattenModelRows(items, activeFilter);
    return SliverList.builder(
      itemCount: rows.length,
      itemBuilder: (context, index) => _buildRow(
        context: context,
        row: rows[index],
        chatModel: chatModel,
        loadingDetectedUri: loadingDetectedUri,
        showGroupCounts: showGroupCounts,
        notifier: notifier,
        onShowDetails: onShowDetails,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      slivers: [
        buildSliver(
          items: items,
          chatModel: chatModel,
          activeFilter: activeFilter,
          loadingDetectedUri: loadingDetectedUri,
          notifier: notifier,
          onShowDetails: onShowDetails,
        ),
      ],
    );
  }

  /// Presenta cada separador o tarjeta y evita duplicar badges de conteo.
  static Widget _buildRow({
    required BuildContext context,
    required _ListRow row,
    required String chatModel,
    String? loadingDetectedUri,
    required bool showGroupCounts,
    required ModelsNotifier notifier,
    required ValueChanged<UnifiedModelItem> onShowDetails,
  }) => switch (row) {
    _DividerRow(:final label, :final topGap) => Padding(
      padding: EdgeInsets.only(top: topGap),
      child: ModelsSectionDivider(label: label),
    ),
    _SectionHeaderRow(:final title, :final count) =>
      IosSectionHeader(
        title: title,
        count: showGroupCounts ? count : null,
      ),
    _ModelRow(:final item) => _buildCard(
      context: context,
      item: item,
      chatModel: chatModel,
      loadingDetectedUri: loadingDetectedUri,
      notifier: notifier,
      onShowDetails: onShowDetails,
    ),
  };

  static Widget _buildCard({
    required BuildContext context,
    required UnifiedModelItem item,
    required String chatModel,
    String? loadingDetectedUri,
    required ModelsNotifier notifier,
    required ValueChanged<UnifiedModelItem> onShowDetails,
  }) {
    final isVoice = item.catalog?.isVoiceStt ?? false;
    final isActive =
        item.runtimeReady &&
        (isVoice
            ? WhisperSttService.instance.activeModelFile == item.fileName
            : chatModel.toLowerCase() == item.name.toLowerCase());
    final status = item.installed && !item.runtimeReady
        ? ModelUiStatus.runtimeUnavailable
        : isActive
        ? ModelUiStatus.active
        : (item.isDownloading
              ? ModelUiStatus.downloading
              : (item.installed
                    ? ModelUiStatus.installed
                    : ModelUiStatus.available));

    final isDetectedLoading =
        item.detected != null && item.detected!.uri == loadingDetectedUri;
    return ModelPerspectiveCard(
      item: item,
      isActive: isActive,
      isLoading: (item.catalog?.loading ?? false) || isDetectedLoading,
      status: status,
      onTapDetails: () => onShowDetails(item),
      onUse: !item.runtimeReady
          ? null
          : () => isActive
                ? (isVoice
                      ? notifier.unloadVoiceModel()
                      : notifier.unloadModel())
                : (item.isCatalog
                      ? notifier.loadModel(item.catalog!.id)
                      : notifier.useDetected(item.detected!)),
      onDownload: item.isCatalog
          ? () => notifier.downloadModel(item.catalog!.id)
          : null,
      onCancel: item.isCatalog ? () => notifier.cancelDownload() : null,
      onUnload: () =>
          isVoice ? notifier.unloadVoiceModel() : notifier.unloadModel(),
      onDelete: item.isCatalog || item.detected != null
          ? () => confirmModelDeletion(
              context: context,
              modelName: item.name,
              fileName: item.fileName,
              delete: () => item.isCatalog
                  ? notifier.deleteModel(item.catalog!.id)
                  : notifier.deleteDetectedModel(item.detected!),
            )
          : null,
    );
  }
}
