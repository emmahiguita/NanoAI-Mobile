// browser_service_inspector_sheet.dart — Inspector DevTools completo del navegador.
//
// QUÉ HACE:
// Muestra en tiempo real tráfico de red/APIs, Trackers, Service Workers, DOM/HTML
// vivo de la página, Storage (Cookies/localStorage/sessionStorage) y Consola JS interactiva.
//
// CÓMO FUNCIONA:
// Consulta snapshots periódicos cada 1.5s mediante [BrowserServiceInspector.capture]
// y delega las vistas de DOM, Storage y Consola JS a `browser_devtools_tabs.part.dart`.
//
// POR QUÉ:
// Permite auditar qué hay detrás de cualquier web con diseño ejecutivo monocromático (< 200 líneas).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../../domain/browser_privacy_shield_rules.dart';
import '../../domain/browser_service_inspector_script.dart';

part 'browser_devtools_tabs.part.dart';
part 'browser_service_inspector_card.part.dart';

class BrowserServiceInspectorSheet extends StatefulWidget {
  const BrowserServiceInspectorSheet({
    super.key,
    required this.controller,
    required this.pageUrl,
  });

  final InAppWebViewController controller;
  final String pageUrl;

  static Future<void> show({
    required BuildContext context,
    required InAppWebViewController? controller,
    required String pageUrl,
  }) async {
    if (controller == null) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => BrowserServiceInspectorSheet(
        controller: controller,
        pageUrl: pageUrl,
      ),
    );
  }

  @override
  State<BrowserServiceInspectorSheet> createState() =>
      _BrowserServiceInspectorSheetState();
}

class _BrowserServiceInspectorSheetState
    extends State<BrowserServiceInspectorSheet> {
  BrowserServiceSnapshot? _snapshot;
  bool _loading = true;
  Timer? _liveTimer;
  String _filter = 'all';
  final TextEditingController _jsCtrl = TextEditingController();
  final TextEditingController _domSearchCtrl = TextEditingController();
  String _domQuery = '';

  @override
  void initState() {
    super.initState();
    _refresh();
    _liveTimer = Timer.periodic(const Duration(milliseconds: 1500), (_) {
      if (mounted && !_loading) _refresh(silent: true);
    });
  }

  @override
  void dispose() {
    _liveTimer?.cancel();
    _jsCtrl.dispose();
    _domSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _refresh({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    final snap = await BrowserServiceInspector.capture(widget.controller);
    if (!mounted) return;
    setState(() {
      _snapshot = snap;
      _loading = false;
    });
  }

  Future<void> _evalJs() async {
    final code = _jsCtrl.text.trim();
    if (code.isEmpty) return;
    _jsCtrl.clear();
    await BrowserServiceInspector.evalJs(widget.controller, code);
    await _refresh(silent: true);
  }

  bool _isTracker(String host) => BrowserPrivacyShieldRules.blockedDomains.any(
        (d) => host == d || host.endsWith('.$d'),
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final snap = _snapshot;
    final items = (snap?.resources ?? const <BrowserInspectedResource>[])
        .where((r) => switch (_filter) {
              'api' => r.isApi,
              'alerts' => _isTracker(r.host) || r.isExecutable,
              _ => true,
            })
        .toList();

    final grouped = <String, List<BrowserInspectedResource>>{};
    for (final item in items) {
      grouped.putIfAbsent(item.host, () => []).add(item);
    }
    final hosts = grouped.keys.toList();

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.80,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.developer_mode_rounded, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Inspector DevTools (${snap?.pageHost ?? ''})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Actualizar',
                  onPressed: _loading ? null : _refresh,
                  icon: const Icon(Icons.refresh_rounded, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _buildFilterChips(snap),
            const SizedBox(height: 10),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : switch (_filter) {
                      'dom' => _buildDomTab(snap),
                      'storage' => _buildStorageTab(snap),
                      'sw' => _buildTextList(
                          snap?.serviceWorkers ?? const [],
                          'No hay Service Workers activos en este origen.',
                          Icons.memory_rounded,
                        ),
                      'console' => _buildConsoleTab(snap),
                      _ => hosts.isEmpty
                          ? const Center(
                              child: Text('Sin peticiones para este filtro.'),
                            )
                          : ListView.builder(
                              itemCount: hosts.length,
                              itemBuilder: (_, i) {
                                final host = hosts[i];
                                return _ServiceHostCard(
                                  host: host,
                                  resources: grouped[host]!,
                                  isTracker: _isTracker(host),
                                );
                              },
                            ),
                    },
            ),
          ],
        ),
      ),
    );
  }
}
