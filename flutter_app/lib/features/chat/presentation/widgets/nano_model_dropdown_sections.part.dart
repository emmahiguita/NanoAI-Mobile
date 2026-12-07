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

  /// Pie unificado Chat <-> Modelos con acceso directo a Motor PC y Proveedores API.
  Widget _buildManageProvidersFooter(
    BuildContext context,
    ThemeData theme,
    ApiProviderKind? currentProvider, {
    bool compact = false,
  }) {
    final isWide = MediaQuery.sizeOf(context).width >= 820;
    void openProviders() {
      final rootNav = Navigator.of(context, rootNavigator: true);
      Navigator.of(context).pop();
      if (isWide) {
        showNanoGlassWindow<void>(
          context: rootNav.context,
          chrome: NanoWindowChrome.contentOwned,
          constraints: const BoxConstraints(maxWidth: 1060, maxHeight: 740),
          builder: (_) =>
              McpApiProviderSettingsCard(initialProvider: currentProvider),
        );
      } else {
        rootNav.push<void>(
          MaterialPageRoute(
            builder: (_) =>
                McpApiProviderSettingsCard(initialProvider: currentProvider),
          ),
        );
      }
    }

    if (!isWide) {
      return InkWell(
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(12)),
        onTap: openProviders,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 12, vertical: compact ? 7 : 10),
          child: Row(
            children: [
              Icon(CupertinoIcons.slider_horizontal_3, size: 15, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Gestionar proveedores y modelos',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
              const Icon(CupertinoIcons.chevron_right, size: 13),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () {
                final rootNav = Navigator.of(context, rootNavigator: true);
                Navigator.of(context).pop();
                showRemoteInferenceSheet(rootNav.context);
              },
              style: OutlinedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              ),
              icon: const Icon(Icons.hub_rounded, size: 15),
              label: const Text('Motor PC', style: TextStyle(fontSize: 12)),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton.tonalIcon(
              onPressed: openProviders,
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              ),
              icon: const Icon(CupertinoIcons.slider_horizontal_3, size: 14),
              label: const Text('Proveedores', style: TextStyle(fontSize: 12)),
            ),
          ),
        ],
      ),
    );
  }
}
