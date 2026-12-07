import 'dart:async' show unawaited;
import 'dart:math' as math;
import 'package:nanoai/core/widgets/glass_surface.dart';
import 'package:flutter/material.dart';
import 'package:nanoai/core/widgets/navigation/nano_drawer_header.dart';
import 'package:nanoai/core/widgets/nano_viewport_column.dart';
import '../../../../core/widgets/navigation/nano_shell_bar_scope.dart';
import '../../../../core/widgets/navigation/nano_universal_input.dart';
import '../../../../core/widgets/navigation/nano_dock_geometry.dart'
    show nanoDockBottomReserve;
import '../../../../core/widgets/navigation/nano_nav_constants.dart'
    show kNanoBarScrollReserve, kNanoBarScrollReserveLandscape;
import '../widgets/mcp/mcp_tools_browser.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/providers/settings_provider.dart';

import '../../engine/agent_dependencies.dart';
import '../../engine/mcp/mcp_connection_registry.dart';
import '../../engine/mcp/mcp_server_persistence.dart';
import '../../engine/mcp/mcp_store_catalog.dart';
import '../../engine/orchestration/execution_journal.dart';
import '../../engine/skills/prompt_skill_provider.dart';
import '../automation_visual_theme.dart';
import '../widgets/mcp/mcp_api_connections_section.dart';
import '../widgets/mcp/mcp_graph_components.dart';
import '../widgets/mcp/mcp_graph_viewport.dart';
import '../widgets/mcp/mcp_store_components.dart';
import '../widgets/mcp/mcp_telemetry_components.dart';
import '../widgets/mcp/mcp_tool_test_dialog.dart';
import '../widgets/mcp/mcp_connected_servers_section.dart';
import '../widgets/mcp/mcp_registry_catalog_section.dart';
import '../widgets/mcp/nano_phone_mcp_card.dart';
import 'skill_manager_screen.dart';
import '../../../browser/presentation/widgets/nano_plugin_center_sheet.dart';
import 'mcp_platform_status.dart';

part 'mcp_hub_chrome.dart';
part 'mcp_hub_refresh.dart';
part 'mcp_hub_graph.dart';
part 'mcp_hub_graph_layout.dart';
part 'mcp_hub_platform_nodes.dart';
part 'mcp_hub_server_nodes.dart';
part 'mcp_hub_journal.dart';
part 'mcp_hub_store.dart';
part 'mcp_hub_store_filters.dart';

/// Hub MCP: herramientas observadas, registro fechado y conexiones.
/// El grafo es una vista alternativa; no certifica ejecución ni salud del modelo.
class McpSkillsHubScreen extends ConsumerStatefulWidget {
  const McpSkillsHubScreen({super.key});

  @override
  ConsumerState<McpSkillsHubScreen> createState() => _McpSkillsHubScreenState();
}

class _McpSkillsHubScreenState extends ConsumerState<McpSkillsHubScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  String? _graphServer;

  // Estado local para telemetría
  DateTime? _journalCapturedAt;
  String _logFilter = 'all';
  bool _refreshingCatalog = false;
  bool _showGraph = false;
  bool _freePhysics = false;
  bool _orbit3D = true;
  bool _nativeCpp3D = false;
  int _graphResetToken = 0;
  bool _refreshingLogs = false;
  List<ExecutionJournalEntry> _journalEntries = const [];

  // Conteo real de skills cargadas (SKILL.md y skills verificadas)
  int _promptSkillsTotal = 0;
  int _promptSkillsActive = 0;
  int _approvedSkillsCount = 0;
  int _draftSkillsCount = 0;

  // Estado para la tienda
  String _storeSearchQuery = '';
  McpStoreCategory _selectedStoreCategory = McpStoreCategory.all;
  final TextEditingController _searchController = TextEditingController();
  final McpStoreCatalog _catalog = const McpStoreCatalog();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadJournal();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initHubOverview());
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadJournal() async {
    if (!mounted || _refreshingLogs) return;
    setState(() => _refreshingLogs = true);
    try {
      final journal = ref.read(executionJournalProvider);
      final entries = await journal.all();
      if (mounted) {
        setState(() {
          _journalCapturedAt = DateTime.now();
          _journalEntries = entries.reversed.toList();
          _refreshingLogs = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _refreshingLogs = false);
    }
  }

  @override
  /// Consume la reserva inferior compartida sin cambiar la capsula flotante ni sus acciones.
  Widget build(BuildContext context) {
    final visualMode = AutomationVisual.modeFromSetting(
      ref.watch(settingsProvider.select((settings) => settings.themeMode)),
    );

    return AnimatedTheme(
      data: AutomationVisual.theme(context, mode: visualMode),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      child: Builder(
        builder: (context) {
          final visual = AutomationVisual.of(context);
          return Scaffold(
            resizeToAvoidBottomInset: false,
            backgroundColor: Colors.transparent,
            body: Stack(
              fit: StackFit.expand,
              children: [
                const AutomationBackdrop(),
                NanoShellBarScope(
                  slotId: 'mcp_hub',
                  child: NanoInputScope(
                    scopeId: 'mcp_hub',
                    controller: _searchController,
                    hint: 'Buscar skills, herramientas o MCP…',
                    clearOnSubmit: false,
                    onChanged: (value) =>
                        _update(() => _storeSearchQuery = value),
                    onSubmit: (_) => FocusScope.of(context).unfocus(),
                    child: SafeArea(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final textScale =
                            MediaQuery.textScalerOf(context).scale(16) / 16;
                        final inlineTabs =
                            constraints.maxWidth >= 600 * textScale;
                        return NanoViewportColumn(
                          header: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _buildHeader(context, visual, inlineTabs),
                              if (!inlineTabs) _buildTabBar(visual),
                            ],
                          ),
                          body: TabBarView(
                            controller: _tabController,
                            physics: const NeverScrollableScrollPhysics(),
                            children: [
                              _buildCapabilitiesTab(visual),
                              _buildTelemetryTab(visual),
                              _buildStoreTab(visual),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // Las partes comparten un único dueño del estado y respetan su montaje.
  void _update(VoidCallback change) {
    if (mounted) setState(change);
  }
}
