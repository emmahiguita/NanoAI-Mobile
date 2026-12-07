// nano_desktop_nav_rail.dart — Barra lateral expandible Liquid Glass para escritorio PC (< 180 líneas).
//
// QUÉ HACE:
// Reemplaza el dock inferior móvil por una barra lateral profesional expandible (64 ↔ 192 px)
// con todos los accesos de escritorio: Inicio, Chat, Modelos, Navegador, Terminal, Base de datos,
// WhatsApp y Ajustes, con indicador óptico animado, hover/press spring y badges de atajos.
//
// CÓMO FUNCIONA:
// Mantiene el estado expandido/colapsado localmente con `AnimatedContainer` (respetando
// `MediaQuery.disableAnimationsOf(context)`) y delega cada ítem a `_DesktopRailItem`.
//
// POR QUÉ EXISTE:
// Ofrece una experiencia de navegación nativa de escritorio distinta al dock móvil (< 199 líneas).
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/theme/nano_motion.dart';

import 'nano_desktop_workspace_provider.dart';
import '../nano_destination.dart';

part 'nano_desktop_nav_rail_entries.part.dart';
part 'nano_desktop_nav_rail_item.part.dart';
part 'nano_desktop_nav_drag_feedback.part.dart';

/// Riel lateral izquierdo Liquid Glass expandible con todos los accesos de escritorio PC.
class NanoDesktopNavRail extends ConsumerStatefulWidget {
  const NanoDesktopNavRail({
    super.key,
    required this.selected,
    required this.onSelectDestination,
    this.router,
    this.location,
  });

  final NanoDestination? selected;
  final ValueChanged<int> onSelectDestination;
  final GoRouter? router;
  final String? location;

  @override
  ConsumerState<NanoDesktopNavRail> createState() => _NanoDesktopNavRailState();
}

class _NanoDesktopNavRailState extends ConsumerState<NanoDesktopNavRail> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final isLight = Theme.of(context).brightness == Brightness.light;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final location = widget.location ?? _routeLocation(context);
    final router = widget.router ?? GoRouter.of(context);
    final splitOpen = ref.watch(
      nanoDesktopWorkspaceProvider.select((s) => s.isOpen),
    );

    final primary = _buildPrimaryDesktopEntries(
      selected: widget.selected,
      location: location,
      onSelectDestination: widget.onSelectDestination,
      router: router,
    );
    final tools = _buildToolDesktopEntries(
      ref: ref,
      location: location,
      splitOpen: splitOpen,
      router: router,
    );

    final settingsEntry = _DesktopRailEntry(
      label: 'Ajustes',
      icon: CupertinoIcons.gear,
      activeIcon: CupertinoIcons.gear_solid,
      selected: widget.selected == NanoDestination.settings,
      workspaceTool: DesktopWorkspaceTool.settings,
      shortcut: 'Ctrl+4',
      onTap: () => widget.onSelectDestination(NanoDestination.settings.index),
    );

    final toggleEntry = _DesktopRailEntry(
      label: _expanded ? 'Colapsar' : 'Expandir',
      icon: CupertinoIcons.sidebar_left,
      activeIcon: CupertinoIcons.sidebar_left,
      selected: false,
      onTap: () => setState(() => _expanded = !_expanded),
    );

    return AnimatedContainer(
      duration: reduced ? Duration.zero : NanoMotionDurations.emphasized,
      curve: NanoMotionCurves.emphasized,
      width: _expanded ? 178 : 52,
      decoration: BoxDecoration(
        color: isLight
            ? colors.surface.withValues(alpha: 0.92)
            : colors.surfaceVariant.withValues(alpha: 0.28),
        border: Border(
          right: BorderSide(
            color: colors.outlineVariant.withValues(
              alpha: isLight ? 0.45 : 0.22,
            ),
            width: 0.85,
          ),
        ),
      ),
      child: SafeArea(
        right: false,
        child: ClipRect(
          child: Column(
            children: [
              const SizedBox(height: 8),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      for (final item in primary)
                        _DesktopRailItem(
                          entry: item,
                          expanded: _expanded,
                          colors: colors,
                        ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        child: Divider(
                          height: 1,
                          color: colors.outlineVariant.withValues(
                            alpha: isLight ? 0.35 : 0.20,
                          ),
                        ),
                      ),
                      for (final item in tools)
                        _DesktopRailItem(
                          entry: item,
                          expanded: _expanded,
                          colors: colors,
                        ),
                    ],
                  ),
                ),
              ),
              _DesktopRailItem(
                entry: toggleEntry,
                expanded: _expanded,
                colors: colors,
              ),
              _DesktopRailItem(
                entry: settingsEntry,
                expanded: _expanded,
                colors: colors,
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  /// Lee la ruta dentro del shell o usa la ubicación inyectada por el host global.
  String _routeLocation(BuildContext context) {
    try {
      return GoRouterState.of(context).matchedLocation;
    } catch (_) {
      return '';
    }
  }
}
