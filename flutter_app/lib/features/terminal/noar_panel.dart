// noar_panel.dart — Ventana flotante de biblioteca de comandos guardados estilo Liquid Glass.
//
// QUÉ HACE:
// Presenta la colección de comandos verificados de Linux, diagnósticos del sistema
// y bots agénticos de Nano con alta legibilidad, categorización y ejecución con un toque.
//
// CÓMO FUNCIONA:
// Muestra un modal con búsqueda en tiempo real, selector de categorías por chips,
// bloque de código monoespaciado de alto contraste y botones de copiar o ejecutar.
//
// POR QUÉ:
// Facilita la operación de la terminal eliminando la fricción de memorizar flags
// o escribir comandos largos en el teclado móvil (UX/Accesibilidad).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'noar_builtin_commands.dart';

part 'noar_panel_card.part.dart';
part 'noar_panel_code_box.part.dart';
part 'noar_panel_header.part.dart';
part 'noar_panel_tags.part.dart';

/// Noar Command Library — ventana flotante estilo Liquid Glass.
class NoarPanel extends StatefulWidget {
  final List<Map<String, dynamic>> library;
  final Color fg;
  final bool dark;

  /// Callback para inyectar y ejecutar el comando en el terminal activo.
  final void Function(String cmd)? onUse;

  const NoarPanel({
    super.key,
    required this.library,
    required this.fg,
    required this.dark,
    this.onUse,
  });

  @override
  State<NoarPanel> createState() => _NoarPanelState();
}

class _NoarPanelState extends State<NoarPanel> {
  String _search = '';
  String _activeTag = 'all';
  final _searchCtl = TextEditingController();

  // Acento limpio alineado con los tokens de color de Nano (sin neón).

  List<Map<String, dynamic>> get _filtered {
    final all = [...noarBuiltinCommands, ...widget.library];
    return all.where((c) {
      final tag = c['tag'] as String? ?? 'general';
      if (_activeTag != 'all' && tag != _activeTag) return false;
      if (_search.isNotEmpty) {
        final q = _search.toLowerCase();
        final cmd = (c['cmd'] as String? ?? '').toLowerCase();
        final desc = (c['desc'] as String? ?? '').toLowerCase();
        if (!cmd.contains(q) && !desc.contains(q)) return false;
      }
      return true;
    }).toList();
  }

  void _copy(String text) {
    Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.selectionClick();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Copiado: $text',
          style: const TextStyle(fontFamily: 'JetBrainsMono', fontSize: 12),
        ),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  void _use(String cmd) {
    HapticFeedback.mediumImpact();
    if (widget.onUse == null) {
      _copy(cmd);
      return;
    }
    widget.onUse!(cmd);
    Navigator.pop(context);
  }

  @override
  void dispose() {
    _searchCtl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.dark;
    final items = _filtered;
    final mq = MediaQuery.sizeOf(context);
    final accent = Theme.of(context).colorScheme.primary;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: mq.height * 0.85),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _NoarHeader(
            itemCount: items.length,
            isDark: isDark,
            accent: accent,
          ),
          _NoarSearchBar(
            controller: _searchCtl,
            isDark: isDark,
            accent: accent,
            onChanged: (v) => setState(() => _search = v.trim()),
            onClear: () {
              _searchCtl.clear();
              setState(() => _search = '');
            },
          ),
          _NoarTagSelector(
            activeTag: _activeTag,
            isDark: isDark,
            accent: accent,
            onSelectTag: (tag) => setState(() => _activeTag = tag),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: items.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.search_off_rounded,
                          size: 38,
                          color: Theme.of(context)
                              .colorScheme
                              .onSurfaceVariant
                              .withValues(alpha: 0.45),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Sin comandos que coincidan con la búsqueda',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12.5,
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 16),
                    itemCount: items.length,
                    itemBuilder: (_, i) {
                      final cmd = items[i];
                      return _NoarCommandCard(
                        cmd: cmd,
                        tagLabel: _noarTagLabel(cmd['tag'] as String?),
                        isHistory: cmd.containsKey('ts'),
                        isDark: isDark,
                        accent: accent,
                        onCopy: () => _copy(cmd['cmd'] as String? ?? ''),
                        onUse: () => _use(cmd['cmd'] as String? ?? ''),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
