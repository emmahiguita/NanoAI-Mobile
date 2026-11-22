library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';
import '../../../../core/models/catalog_models.dart';
import '../../../../core/providers/chat_provider.dart';
import '../../../../core/services/nano_inference_coordinator.dart';
import '../../../../core/services/whisper_stt_service.dart';
import '../../../../core/services/runtime_engine.dart';
import '../../../../core/theme/nano_breakpoint.dart';
import '../../../../core/widgets/nano_notice.dart';
import '../../../../core/widgets/navigation/nano_universal_input.dart';
import '../../domain/local_model.dart';
import '../../application/models_provider.dart';
import '../widgets/inference_benchmark_sheet.dart';
import '../widgets/model_catalog_types.dart';
import '../widgets/model_download_feedback.dart';
import '../widgets/model_delete_confirmation.dart';
import '../widgets/model_floating_dialog_route.dart';
import '../widgets/models_landscape_view.dart';
import '../widgets/models_portrait_view.dart';
import '../widgets/models_screen_actions.dart';
import '../widgets/models_top_nav_tabs.dart';

part 'models_screen_actions.part.dart';

class ModelsScreen extends ConsumerStatefulWidget {
  const ModelsScreen({super.key});

  @override
  ConsumerState<ModelsScreen> createState() => _ModelsScreenState();
}

class _ModelsScreenState extends ConsumerState<ModelsScreen>
    with WidgetsBindingObserver {
  final _search = TextEditingController();
  String _filter = 'Todos';
  ModelsCatalogTab _activeTab = ModelsCatalogTab.explorar;
  Set<String> _favorites = {};
  final Set<String> _observedDownloads = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      ref.read(modelsProvider.notifier).maybeAutoScanAll();
      WhisperSttService.instance.init();
      final favs = await ModelsScreenActions.loadFavorites();
      if (mounted) setState(() => _favorites = favs);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(modelsProvider.notifier).maybeAutoScanAll();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _search.dispose();
    super.dispose();
  }

  /// Conserva la selección al alternar entre catálogo simple y dos paneles.
  @override
  Widget build(BuildContext context) {
    _listenDownloadState();

    final state = ref.watch(modelsProvider);
    final notifier = ref.read(modelsProvider.notifier);
    // Selección guardada y motor cargado son estados distintos.
    final engine = ref.watch(runtimeEngineProvider);
    final chatModel = engine.phase == EnginePhase.ready
        ? ref.watch(chatProvider).activeModel
        : '';

    final query = _search.text.trim().toLowerCase();
    final items = ModelFilterHelper.filter(
      catalog: state.models,
      detected: state.detected,
      query: query,
      filter: _filter,
      favorites: _favorites,
    );

    final catalogInstalledGb = state.models
        .where((m) => m.installed)
        .fold(0.0, (acc, m) => acc + m.sizeGb);
    final detectedInstalledGb = state.detected
        .where((d) => d.usable && d.sizeBytes > 0)
        .fold(0.0, (acc, d) => acc + d.sizeBytes / (1024 * 1024 * 1024));
    final totalInstalledGb = catalogInstalledGb + detectedInstalledGb;
    final totalInstalledCount =
        state.models.where((m) => m.installed).length +
        state.detected.where((d) => d.usable).length;
    final downloadsCount = state.models.where((m) => m.isDownloading).length;
    final canReturnToExplore =
        (_activeTab == ModelsCatalogTab.explorar && _filter != 'Todos') ||
        _search.text.isNotEmpty;

    return PopScope(
      canPop: !canReturnToExplore,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_search.text.isNotEmpty) _search.clear();
        if (_filter != 'Todos') setState(() => _filter = 'Todos');
      },
      child: NanoInputScope(
        scopeId: 'models',
        controller: _search,
        hint: 'Buscar modelos…',
        clearOnSubmit: false,
        onChanged: (_) => setState(() {}),
        onSubmit: (_) => FocusScope.of(context).unfocus(),
        child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          top: true,
          bottom: false,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
              return constraints.maxWidth >= NanoBreakpoints.compactMax * scale
                  ? ModelsLandscapeView(
                      state: state,
                      notifier: notifier,
                      chatModel: chatModel,
                      searchController: _search,
                      activeFilter: _filter,
                      activeTab: _activeTab,
                      items: items,
                      totalInstalledGb: totalInstalledGb,
                      totalInstalledCount: totalInstalledCount,
                      favoritesCount: _favorites.length,
                      downloadsCount: downloadsCount,
                      onFilterChanged: (f) => setState(() => _filter = f),
                      onTabChanged: _onTabChanged,
                      onSearchChanged: (_) => setState(() {}),
                      onPickDownloadDir: _pickDownloadDir,
                      onOpenBenchmark: () => _openBenchmark(state.models),
                      onRefreshCatalog: () => notifier.refreshCatalogAndStorage(),
                      onShowDetails: (it) => _showDetails(context, it, items),
                      onSelectRecommendedModel: (name) =>
                          _onSelectModelByName(items, name),
                    )
                  : ModelsPortraitView(
                      state: state,
                      notifier: notifier,
                      chatModel: chatModel,
                      searchController: _search,
                      activeFilter: _filter,
                      activeTab: _activeTab,
                      items: items,
                      totalInstalledGb: totalInstalledGb,
                      totalInstalledCount: totalInstalledCount,
                      favoritesCount: _favorites.length,
                      downloadsCount: downloadsCount,
                      onFilterChanged: (f) => setState(() => _filter = f),
                      onTabChanged: _onTabChanged,
                      onSearchChanged: (_) => setState(() {}),
                      onPickDownloadDir: _pickDownloadDir,
                      onOpenBenchmark: () => _openBenchmark(state.models),
                      onRefreshCatalog: () => notifier.refreshCatalogAndStorage(),
                      onShowDetails: (it) => _showDetails(context, it, items),
                      onSelectRecommendedModel: (name) =>
                          _onSelectModelByName(items, name),
                    );
            },
          ),
        ),
        ),
      ),
    );
  }
}
