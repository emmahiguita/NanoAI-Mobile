// browser_devtools_security_view.dart — Pestaña de Auditoría Web, Red Real y Kali/WebVM.
// QUÉ HACE: Presenta en vivo el análisis de seguridad del sitio abierto (DNS, TLS X.509,
//   puertos TCP sin root, cabeceras HSTS/CSP/CORS, cookies e higiene DOM) junto a la
//   consola Kali PRoot real y lanzadores Linux WebAssembly (`webvm.io` / `copy.sh/v86`).
// CÓMO FUNCIONA: Adapta columnas lado a lado en horizontal (`maxWidth >= 540`) o apiladas
//   en vertical con Material 3 Expressive (`StadiumBorder`, `Inter`, `JetBrainsMono`).
// POR QUÉ EXISTE: Integra auditoría de red profesional y ética sin simulaciones (< 199 líneas).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:go_router/go_router.dart';

import '../../application/browser_kali_bridge.dart';
import '../../application/browser_security_auditor.dart';
import '../../domain/browser_security_audit_model.dart';
import '../../domain/browser_service_snapshot.dart';
import 'browser_dialog_helper.dart';

part 'browser_devtools_kali_card.part.dart';
part 'browser_devtools_security_findings.part.dart';

/// Vista DevTools de seguridad de red, TLS, cabeceras HTTP y puente real Kali PRoot.
class BrowserDevToolsSecurityView extends StatefulWidget {
  const BrowserDevToolsSecurityView({
    super.key,
    required this.controller,
    required this.pageUrl,
    required this.resources,
    required this.nativeCookies,
    this.onOpenUrlTab,
  });

  final InAppWebViewController? controller;
  final String pageUrl;
  final List<BrowserInspectedResource> resources;
  final List<BrowserCookieEntry> nativeCookies;
  final ValueChanged<String>? onOpenUrlTab;

  @override
  State<BrowserDevToolsSecurityView> createState() =>
      _BrowserDevToolsSecurityViewState();
}

class _BrowserDevToolsSecurityViewState extends State<BrowserDevToolsSecurityView> {
  BrowserSecurityAuditReport? _report;
  BrowserKaliStatus? _kaliStatus;
  bool _auditing = false;
  bool _runningKali = false;
  int _auditSeq = 0;
  final List<String> _kaliOutput = [];

  @override
  void initState() {
    super.initState();
    _loadKaliStatus();
    if (widget.pageUrl.startsWith('http')) _runAudit();
  }

  @override
  void didUpdateWidget(covariant BrowserDevToolsSecurityView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pageUrl != widget.pageUrl && widget.pageUrl.startsWith('http')) {
      _runAudit();
    }
  }

  Future<void> _loadKaliStatus() async {
    final st = await BrowserKaliBridge.inspectStatus();
    if (mounted) setState(() => _kaliStatus = st);
  }

  /// Ejecuta la auditoría descartando resultados obsoletos si la URL cambia en vuelo.
  Future<void> _runAudit() async {
    final seq = ++_auditSeq;
    setState(() => _auditing = true);
    final res = await BrowserSecurityAuditor.audit(
      pageUrl: widget.pageUrl,
      controller: widget.controller,
      knownCookies: widget.nativeCookies,
    );
    if (!mounted || seq != _auditSeq) return;
    setState(() {
      _report = res;
      _auditing = false;
    });
  }

  Future<void> _runKaliCommand(String presetId) async {
    if (_runningKali) return;
    setState(() {
      _runningKali = true;
      _kaliOutput..clear()..add('> kali [$presetId] ${widget.pageUrl}');
    });
    await BrowserKaliBridge.runDefensiveAudit(
      targetUrl: widget.pageUrl,
      presetId: presetId,
      onOut: (line) {
        if (mounted) setState(() => _kaliOutput.add(line));
      },
      onErr: (line) {
        if (mounted) setState(() => _kaliOutput.add('! $line'));
      },
    );
    if (mounted) setState(() => _runningKali = false);
  }

  Future<void> _exportHarToCaptures() async {
    final host = Uri.tryParse(widget.pageUrl)?.host ?? 'web';
    final res = await BrowserKaliBridge.exportHarCapture(resources: widget.resources, host: host);
    if (!mounted) return;
    final msg = res.appPath == null
        ? 'No hay directorio captures disponible todavía.'
        : 'HAR guardado${res.kaliGuestPath != null ? " + sincronizado a ${res.kaliGuestPath}" : ""}';
    BrowserDialogHelper.showFeedback(context, msg);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final rep = _report;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilledButton.tonalIcon(
              style: FilledButton.styleFrom(visualDensity: VisualDensity.compact, shape: const StadiumBorder()),
              onPressed: _auditing ? null : _runAudit,
              icon: _auditing ? const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.shield_outlined, size: 15),
              label: const Text('Auditar Red + Web', style: TextStyle(fontFamily: 'Inter', fontSize: 11)),
            ),
            if (rep != null)
              ActionChip(
                visualDensity: VisualDensity.compact,
                shape: const StadiumBorder(),
                avatar: const Icon(Icons.copy_rounded, size: 14),
                label: Text('Copiar (${rep.issueCount} alertas)', style: const TextStyle(fontFamily: 'Inter', fontSize: 10.5)),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: rep.toSummaryReport()));
                  BrowserDialogHelper.showFeedback(context, 'Informe de seguridad copiado');
                },
              ),
          ],
        ),
        const SizedBox(height: 6),
        Expanded(
          child: LayoutBuilder(
            builder: (context, c) {
              if (c.maxWidth >= 540) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 5, child: SingleChildScrollView(child: _buildAuditFindingsColumn(scheme))),
                    const SizedBox(width: 8),
                    Expanded(flex: 5, child: SingleChildScrollView(child: _buildKaliAndWebLinuxSection(scheme))),
                  ],
                );
              }
              return SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildAuditFindingsColumn(scheme),
                    const SizedBox(height: 8),
                    _buildKaliAndWebLinuxSection(scheme),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
