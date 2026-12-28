// browser_service_inspector_sheet.dart — Workspace DevTools Web en Tiempo Real (Acoplado/Flotante).
// QUÉ HACE: Coordina el Analizador de Red Waterfall, Inspector de Elementos DOM/CSS con selector
//   visual en vivo, Consola JS/Nativa, Aplicación (`CookieManager` HttpOnly) y Plugin PC7.
// CÓMO FUNCIONA: Escucha de forma reactiva [browserDevToolsTelemetryProvider] sin timers de
//   sondeo periódico, usa `Overlay.wrap` contra errores "No Overlay" y soporta división acoplada.
// POR QUÉ EXISTE: Provee inspección profesional 100% real en vertical y horizontal (< 199 líneas).
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/widgets/nano_glass_window.dart';
import '../../application/browser_devtools_telemetry.dart';
import '../../application/browser_tab_notifier.dart';
import '../../application/browser_webview_registry.dart';
import '../../domain/browser_service_inspector_script.dart';
import 'browser_devtools_automation_view.dart';
import 'browser_devtools_elements_view.dart';
import 'browser_devtools_network_view.dart';
import 'browser_devtools_pc7_view.dart';
import 'browser_devtools_security_view.dart';
import 'browser_devtools_storage_view.dart';
import 'browser_dialog_helper.dart';
import 'nano_plugin_center_sheet.dart';

part 'browser_devtools_body.part.dart';
part 'browser_devtools_tabs.part.dart';
part 'browser_service_inspector_card.part.dart';

/// Superficie DevTools acoplable junto al WebView vivo o desplegable en ventana de cristal.
class BrowserServiceInspectorSheet extends ConsumerStatefulWidget {
  const BrowserServiceInspectorSheet({
    super.key,
    required this.controller,
    required this.pageUrl,
    this.tabId,
    this.isDocked = false,
  });

  final InAppWebViewController? controller;
  final String pageUrl;
  final String? tabId;
  final bool isDocked;

  /// Abre el Inspector en ventana de cristal segura con `Overlay.wrap` cuando no está acoplado.
  static Future<void> show({
    required BuildContext context,
    required InAppWebViewController? controller,
    required String pageUrl,
    String? tabId,
  }) async {
    if (controller == null) return;
    await showNanoGlassWindow<void>(
      context: context,
      chrome: NanoWindowChrome.contentOwned,
      constraints: const BoxConstraints(maxWidth: 760, maxHeight: 620),
      builder: (_) => BrowserServiceInspectorSheet(
        controller: controller, pageUrl: pageUrl, tabId: tabId,
      ),
    );
  }

  @override
  ConsumerState<BrowserServiceInspectorSheet> createState() =>
      _BrowserServiceInspectorSheetState();
}

class _BrowserServiceInspectorSheetState
    extends ConsumerState<BrowserServiceInspectorSheet> {
  BrowserServiceSnapshot? _snapshot;
  bool _loadingSnap = false;
  int _snapSeq = 0;
  int _lastLoadRev = -1;
  InAppWebViewController? _attachedCtrl;
  String _consoleFilter = 'all';
  final TextEditingController _jsCtrl = TextEditingController();
  late final BrowserDevToolsTelemetry _telemetry;

  String get _effectiveTabId =>
      widget.tabId ?? ref.read(browserTabProvider).activeTabId;

  InAppWebViewController? get _effectiveController =>
      widget.controller ??
      ref.read(browserWebViewRegistryProvider).controllerFor(_effectiveTabId);

  @override
  void initState() {
    super.initState();
    _telemetry = ref.read(browserDevToolsTelemetryProvider)
      ..attachInspectorSession()
      ..addListener(_onTelemetryChanged);
    _lastLoadRev = _telemetry.pageLoadRevision;
    _syncAttachedController();
    _refreshSnapshot();
  }

  @override
  void didUpdateWidget(covariant BrowserServiceInspectorSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncAttachedController();
    if (oldWidget.pageUrl != widget.pageUrl || oldWidget.tabId != widget.tabId) _refreshSnapshot();
  }

  /// Apaga determinísticamente sonda, listener, overlay selector y controlador de consola.
  @override
  void dispose() {
    _telemetry
      ..removeListener(_onTelemetryChanged)
      ..detachInspectorSession();
    _detachProbe(_attachedCtrl);
    _attachedCtrl = null;
    _jsCtrl.dispose();
    super.dispose();
  }

  /// Captura DOM, Cookies, Storage y stack PC7 descartando respuestas obsoletas al cambiar pestaña.
  Future<void> _refreshSnapshot() async {
    if (!mounted) return;
    final ctrl = _effectiveController;
    if (ctrl == null) return;
    final seq = ++_snapSeq;
    setState(() => _loadingSnap = true);
    final telemetry = ref.read(browserDevToolsTelemetryProvider);
    final isIsolated = ref.read(browserTabProvider).tabs
        .where((t) => t.id == _effectiveTabId)
        .firstOrNull
        ?.hasIsolatedProfile ?? false;
    final snap = await BrowserServiceInspector.capture(
      ctrl, pageUrl: widget.pageUrl,
      liveResources: telemetry.resourcesFor(_effectiveTabId),
      liveConsole: telemetry.consoleFor(_effectiveTabId),
      isIsolatedProfile: isIsolated,
    );
    if (!mounted || seq != _snapSeq) return;
    setState(() { _snapshot = snap; _loadingSnap = false; });
  }

  void _selectSection(String section) {
    ref.read(browserDevToolsTelemetryProvider).setSection(section);
    if (section == 'elements' ||
        section == 'storage' ||
        section == 'pc7' ||
        section == 'security') {
      _refreshSnapshot();
    }
  }

  void _setConsoleFilter(String filter) => setState(() => _consoleFilter = filter);

  /// Monta el workspace envuelto en `Material` + `Overlay.wrap` evitando cajas rojas "No Overlay".
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final telemetry = ref.watch(browserDevToolsTelemetryProvider);
    final id = _effectiveTabId, ctrl = _effectiveController;
    final liveNet = telemetry.resourcesFor(id), liveLogs = telemetry.consoleFor(id);
    final pickerOn = telemetry.isPickerActive(id), section = telemetry.activeSection;

    return Material(
      type: MaterialType.transparency,
      child: Overlay.wrap(
        child: Container(
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: widget.isDocked
                ? const BorderRadius.vertical(top: Radius.circular(8))
                : BorderRadius.circular(16),
            border: widget.isDocked
                ? Border(top: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.28), width: 0.6))
                : Border.all(color: scheme.outlineVariant.withValues(alpha: 0.35), width: 0.6),
          ),
          // Sin muro inferior opaco: los ListView heredan MediaQuery.padding.bottom para fluir bajo el Dock.
          padding: EdgeInsets.fromLTRB(8, 2, 8, widget.isDocked ? 0 : 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeaderBar(
                scheme: scheme, telemetry: telemetry, net: liveNet,
                logs: liveLogs, pickerOn: pickerOn, activeSection: section,
              ),
              const Divider(height: 2),
              Expanded(
                child: ctrl == null
                    ? const Center(child: Text('Abre una página activa para inspeccionar.'))
                    : _buildActiveBody(ctrl, telemetry, id, liveNet, liveLogs, pickerOn, section),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
