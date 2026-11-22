part of 'nano_model_dropdown_menu.dart';

extension _NanoModelDropdownSections on _NanoModelDropdownMenuState {
  /// Fila de filtros por origen (Todos, En dispositivo, API, CLI / Agentes).
  Widget _buildOriginFilterRow() {
    const tabs = <(ChatModelOrigin?, String)>[
      (null, 'Todos'),
      (ChatModelOrigin.device, 'En dispositivo'),
      (ChatModelOrigin.api, 'API'),
      (ChatModelOrigin.cli, 'CLI / Agentes'),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        children: [
          for (final (origin, label) in tabs)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(
                label: Text(label, style: const TextStyle(fontSize: 11)),
                selected: _filter == origin,
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                onSelected: (_) => setState(() => _filter = origin),
              ),
            ),
        ],
      ),
    );
  }

  /// Construye la lista agrupada por origen verificable (`ChatModelOrigin`).
  Widget _buildGroupedList(
    BuildContext context,
    List<ChatSelectableModel> allModels, {
    required bool isLocalOnly,
    required bool isCliActive,
    required String activeCliModel,
    required String activeModelName,
    required ApiProviderKind? activeProvider,
  }) {
    final filtered = _filter == null
        ? allModels
        : allModels.where((m) => m.origin == _filter).toList();
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final rows = <Widget>[];
    ChatModelOrigin? lastOrigin;

    for (final model in filtered) {
      if (model.origin != lastOrigin) {
        lastOrigin = model.origin;
        rows.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 3),
            child: Text(
              model.origin.sectionTitle,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
                color: onSurface.withValues(alpha: 0.48),
              ),
            ),
          ),
        );
      }
      final isSelected = model.isCli
          ? isCliActive &&
                (model.id.startsWith('cli-model:')
                    ? activeCliModel == model.id.substring('cli-model:'.length)
                    : activeCliModel.isEmpty || activeCliModel == 'gpt-4o-mini')
          : model.isLocal && model.isInstalled
          ? (isLocalOnly && model.displayName == activeModelName)
          : (!isCliActive &&
                !isLocalOnly &&
                !model.isLocal &&
                model.provider == activeProvider);

      rows.add(
        NanoModelListTile(
          model: model,
          isSelected: isSelected,
          onTap: () => _handleSelection(context, model),
        ),
      );
    }
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.symmetric(vertical: 4),
      children: rows,
    );
  }
}
