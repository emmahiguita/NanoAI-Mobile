import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../../domain/browser_privacy_shield_rules.dart';
import '../../domain/browser_service_inspector_script.dart';

part 'browser_service_inspector_card.part.dart';

/// Hoja visual de solo lectura para inspeccionar servicios web, APIs y Service Workers.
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
  final bool _live = true;
  Timer? _liveTimer;
  String _filter = 'all';

  @override
  void initState() {
    super.initState();
    _refresh();
    _liveTimer = Timer.periodic(const Duration(milliseconds: 1500), (_) {
      if (_live && mounted && !_loading) _refresh(silent: true);
    });
  }

  @override
  void dispose() {
    _liveTimer?.cancel();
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
      height: MediaQuery.sizeOf(context).height * 0.78,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.hub_outlined, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Servicios web y red',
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
            Text(
              'Análisis pasivo de tráfico web (no sustituye un antivirus del sistema).',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ChoiceChip(
                    label: Text('Todos (${snap?.resources.length ?? 0})'),
                    selected: _filter == 'all',
                    onSelected: (_) => setState(() => _filter = 'all'),
                  ),
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label: const Text('Solo APIs'),
                    selected: _filter == 'api',
                    onSelected: (_) => setState(() => _filter = 'api'),
                  ),
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label: const Text('Trackers / Alertas'),
                    selected: _filter == 'alerts',
                    onSelected: (_) => setState(() => _filter = 'alerts'),
                  ),
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label: Text('Workers (${snap?.serviceWorkers.length ?? 0})'),
                    selected: _filter == 'sw',
                    onSelected: (_) => setState(() => _filter = 'sw'),
                  ),
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label: Text('Consola (${snap?.consoleLogs.length ?? 0})'),
                    selected: _filter == 'console',
                    onSelected: (_) => setState(() => _filter = 'console'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _filter == 'sw'
                      ? _buildWorkersList(snap?.serviceWorkers ?? const [])
                      : _filter == 'console'
                          ? _buildWorkersList(snap?.consoleLogs ?? const [])
                          : hosts.isEmpty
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
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWorkersList(List<String> workers) {
    if (workers.isEmpty) {
      return const Center(
        child: Text('No hay Service Workers activos en este origen.'),
      );
    }
    return ListView.builder(
      itemCount: workers.length,
      itemBuilder: (_, i) => ListTile(
        leading: const Icon(Icons.memory_rounded, size: 18),
        title: Text(workers[i]),
      ),
    );
  }
}
