// browser_shield_nano_actions.dart — Controles exclusivos Nano: Element Picker y Site Shred.
//
// QUÉ HACE:
// Agrega al panel de Escudos las 3 capacidades propias de Nano frente a Brave:
// 1. Selector visual táctil de elementos molestos + gestión de reglas guardadas por dominio.
// 2. Toggle persistente "Olvidar este sitio al cerrar pestaña" (Auto-Shred).
// 3. Botón "Destruir datos de este sitio (Shred)" con reporte real de lo eliminado.
//
// CÓMO FUNCIONA:
// Escucha [BrowserCustomCosmeticStore.revision], invoca [BrowserElementPicker.start] y
// [BrowserSiteShredder.shredOrigin] de forma aislada sobre el host activo.
//
// POR QUÉ EXISTE:
// Mantiene `browser_privacy_shield_sheet.dart` limpio y por debajo de 199 líneas (SRP).
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../../domain/browser_tab_model.dart';
import '../../infrastructure/browser_custom_cosmetic_store.dart';
import '../../infrastructure/browser_element_picker_script.dart';
import '../../infrastructure/browser_site_shredder.dart';
import 'browser_dialog_helper.dart';

/// Sección compacta de acciones avanzadas por sitio dentro de `BrowserPrivacyShieldSheet`.
class BrowserShieldNanoActions extends StatefulWidget {
  const BrowserShieldNanoActions({
    super.key,
    required this.tab,
    this.controller,
  });

  final BrowserTabModel tab;
  final InAppWebViewController? controller;

  @override
  State<BrowserShieldNanoActions> createState() => _BrowserShieldNanoActionsState();
}

class _BrowserShieldNanoActionsState extends State<BrowserShieldNanoActions> {
  bool _rulesExpanded = false;
  bool _shredding = false;

  @override
  void initState() {
    super.initState();
    BrowserCustomCosmeticStore.ensureLoaded();
  }

  @override
  Widget build(BuildContext context) {
    final host = BrowserCustomCosmeticStore.normalizeHost(Uri.tryParse(widget.tab.url)?.host ?? '');
    if (host.isEmpty) return const SizedBox.shrink();
    final cs = Theme.of(context).colorScheme;

    return ValueListenableBuilder<int>(
      valueListenable: BrowserCustomCosmeticStore.revision,
      builder: (context, _, _) {
        final rules = BrowserCustomCosmeticStore.rulesForHost(host);
        final autoShred = BrowserCustomCosmeticStore.shouldAutoShred(host);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Divider(height: 1),
            ListTile(
              dense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 10),
              leading: Icon(Icons.ads_click_rounded, size: 20, color: cs.primary),
              title: const Text('Bloquear elemento visualmente', style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: const Text('Toca cualquier banner o popup para ocultarlo siempre aquí', style: TextStyle(fontSize: 12)),
              onTap: widget.controller == null
                  ? null
                  : () async {
                      HapticFeedback.selectionClick();
                      final rootCtx = Navigator.of(context, rootNavigator: true).context;
                      final ctrl = widget.controller!;
                      final url = widget.tab.url;
                      Navigator.of(context).pop();
                      await BrowserElementPicker.start(
                        ctrl: ctrl,
                        pageUrl: url,
                        onRuleSaved: (sel) {
                          if (rootCtx.mounted) BrowserDialogHelper.showFeedback(rootCtx, 'Elemento ocultado: $sel');
                        },
                      );
                    },
            ),
            if (rules.isNotEmpty) ...[
              ListTile(
                dense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                leading: const Icon(Icons.visibility_off_outlined, size: 19),
                title: Text('Elementos ocultos (${rules.length})', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                trailing: Icon(_rulesExpanded ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 18),
                onTap: () => setState(() => _rulesExpanded = !_rulesExpanded),
              ),
              if (_rulesExpanded)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: Column(
                    children: [
                      for (final sel in rules)
                        Row(
                          children: [
                            Expanded(child: Text(sel, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant))),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: 'Restaurar elemento',
                              icon: const Icon(Icons.close_rounded, size: 16),
                              onPressed: () async {
                                await BrowserCustomCosmeticStore.removeRule(host, sel);
                                await BrowserCustomCosmeticStore.injectSavedRules(widget.controller, widget.tab.url);
                              },
                            ),
                          ],
                        ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () async {
                            await BrowserCustomCosmeticStore.clearHost(host);
                            await BrowserCustomCosmeticStore.injectSavedRules(widget.controller, widget.tab.url);
                          },
                          child: const Text('Restaurar todos', style: TextStyle(fontSize: 12)),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
            SwitchListTile.adaptive(
              dense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 10),
              secondary: Icon(CupertinoIcons.flame, size: 19, color: autoShred ? cs.error : cs.onSurfaceVariant),
              title: const Text('Olvidar sitio al cerrar pestaña', style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: const Text('Auto-Shred de cookies y almacenamiento al salir', style: TextStyle(fontSize: 12)),
              value: autoShred,
              onChanged: (_) {
                HapticFeedback.selectionClick();
                BrowserCustomCosmeticStore.toggleAutoShred(host);
              },
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 2, 10, 10),
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: cs.error,
                  side: BorderSide(color: cs.error.withValues(alpha: 0.45)),
                ),
                onPressed: _shredding
                    ? null
                    : () async {
                        setState(() => _shredding = true);
                        HapticFeedback.mediumImpact();
                        final rootCtx = Navigator.of(context, rootNavigator: true).context;
                        final nav = Navigator.of(context);
                        final report = await BrowserSiteShredder.shredOrigin(
                          widget.controller,
                          widget.tab.url,
                          hasIsolatedProfile: widget.tab.hasIsolatedProfile,
                          profileId: widget.tab.profileId,
                        );
                        await widget.controller?.reload();
                        if (mounted) nav.pop();
                        if (rootCtx.mounted) {
                          BrowserDialogHelper.showFeedback(
                            rootCtx,
                            'Shred ${report.host}: cookies OK · ${report.indexedDbCount} DB · ${report.cacheCount} cachés · ${report.serviceWorkersCount} SW',
                          );
                        }
                      },
                icon: _shredding
                    ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(CupertinoIcons.flame_fill, size: 16),
                label: const Text('Destruir datos de este sitio (Shred)'),
              ),
            ),
          ],
        );
      },
    );
  }
}
