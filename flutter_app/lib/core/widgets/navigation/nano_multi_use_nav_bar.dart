// nano_multi_use_nav_bar.dart — Panel de navegación inferior flotante Liquid Glass unificado.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../theme/nano_motion.dart';
import 'nano_command_launcher.dart';
import 'nano_destination.dart';
import 'nano_fab_menu.dart';
import 'nano_glyph.dart';
import 'nano_nav_bar_container.dart';
import 'nano_nav_destinations_dock.dart';
import 'nano_nav_mode_provider.dart';
import 'nano_nav_search_panel.dart';
import 'nano_universal_input.dart';

/// Barra de navegación inferior multifunción con cápsula de cristal flotante sin borde.
///
/// 1. Qué hace: Unifica los 3 destinos principales (Inicio, Modelos, Terminal), el botón
///    FAB de Nano AI, el lanzador contextual de herramientas y el panel de búsqueda en una
///    única cápsula iOS Liquid Glass.
/// 2. Para qué sirve: Evita superposiciones de múltiples barras inferiores y preserva una
///    geometría de píldora perfecta (`radius: 999`) cuando opera como barra de navegación.
/// 3. Cómo funciona: Evalúa si existe un panel superior (`hasUpperPanel`) para alternar
///    entre geometría de estadio (`999`) y tarjeta redondeada continua (`28`) sin bordes.
/// 4. Entradas y salidas: Recibe [selected], callbacks de navegación/arrastre y [inputConfig].
/// 5. Dependencias: Riverpod ([nanoNavModeProvider]), [NanoNavBarContainer], [NanoNavDestinationsDock].
/// 6. Estado modificado: No muta estado propio; propaga eventos al shell propietario.
/// 7. Errores controlados: Oculta la barra de destinos cuando el teclado virtual está activo.
/// 8. Responsabilidad arquitectónica: Capa Core/Presentation (ensamblador del dock inferior).
class NanoMultiUseNavBar extends ConsumerWidget {
  const NanoMultiUseNavBar({
    super.key,
    this.navigationVisible = true,
    this.writingVisible = true,
    this.dragOffset = Offset.zero,
    this.onDragStart,
    this.onDragUpdate,
    this.onDragEnd,
    this.onDragCancel,
    this.selected,
    required this.onDestinationSelected,
    required this.searchExpanded,
    required this.keyboardVisible,
    required this.onToggleSearch,
    this.inputConfig,
    this.onSearch,
    this.onVoice,
    this.searchHint = NanoUniversalInputConfig.defaultHint,
    this.brightness,
    this.transparent = false,
    this.onConvertToDrawer,
  });

  final NanoDestination? selected;
  final ValueChanged<NanoDestination> onDestinationSelected;
  final NanoUniversalInputConfig? inputConfig;
  final ValueChanged<String>? onSearch;
  final VoidCallback? onVoice;
  final VoidCallback onToggleSearch;
  final VoidCallback? onConvertToDrawer;
  final String searchHint;
  final Brightness? brightness;
  final Offset dragOffset;
  final VoidCallback? onDragStart, onDragEnd;
  final VoidCallback? onDragCancel;
  final ValueChanged<DragUpdateDetails>? onDragUpdate;
  final bool navigationVisible;
  final bool writingVisible;
  final bool searchExpanded, keyboardVisible, transparent;

  /// Construye la cápsula unificada de cristal líquido adaptando su radio sin distorsión.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeBrightness = brightness ?? Theme.of(context).brightness;
    final navState = ref.watch(nanoNavModeProvider);
    final showFabMenu = navState.isFabMenuOpen && !keyboardVisible;

    final dock = NanoNavDestinationsDock(
      selected: selected,
      brightness: activeBrightness,
      compact: true,
      onSelect: onDestinationSelected,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final showNavigationCapsule = navigationVisible && !keyboardVisible;
        final showSearchBar = writingVisible && searchExpanded && !showFabMenu;
        final showLauncher = writingVisible && !showSearchBar && !showFabMenu;
        final hasUpperPanel = showSearchBar || showLauncher;

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            NanoFabMenu(
              brightness: activeBrightness,
              isOpen: showFabMenu,
              bottomGap: 8,
            ),
            GestureDetector(
              behavior: HitTestBehavior.translucent,
              // Evita robar gestos horizontales al seleccionar texto en el editor activo.
              onPanStart: showSearchBar ? null : (_) => onDragStart?.call(),
              onPanUpdate: showSearchBar ? null : onDragUpdate,
              onPanEnd: showSearchBar ? null : (_) => onDragEnd?.call(),
              onPanCancel: showSearchBar ? null : onDragCancel,
              child: Transform.translate(
                offset: dragOffset,
                child: NanoNavBarContainer(
                  brightness: activeBrightness,
                  isListening: inputConfig?.isListening ?? false,
                  isProcessing: inputConfig?.isGenerating ?? false,
                  compact: true,
                  transparent: transparent,
                  showHandle: false,
                  radius: hasUpperPanel ? 22 : 999,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedSize(
                        duration: NanoMotion.adapt(context, NanoMotionDurations.quick),
                        curve: NanoMotionCurves.emphasized,
                        alignment: Alignment.bottomCenter,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (showSearchBar) ...[
                              Row(
                                key: const ValueKey('contextual-editor'),
                                children: [
                                  Expanded(
                                    child: NanoNavSearchPanel(
                                      brightness: activeBrightness,
                                      compact: true,
                                      inputConfig: inputConfig,
                                      onSearch: onSearch,
                                      onVoice: onVoice,
                                      searchHint: searchHint,
                                    ),
                                  ),
                                  if (!keyboardVisible &&
                                      inputConfig?.keepDockVisible != true)
                                    _InputToggle(expanded: true, onTap: onToggleSearch),
                                ],
                              ),
                              if (showNavigationCapsule) const SizedBox(height: 4),
                            ] else if (showLauncher) ...[
                              NanoCommandLauncher(
                                key: const ValueKey('command-launcher'),
                                controls: inputConfig?.toolControls,
                                tool: inputConfig?.toolContext,
                                hint: inputConfig?.hint ?? searchHint,
                                onAttach: inputConfig?.onAttach,
                                onVoiceConversation: inputConfig?.onVoiceConversation,
                                isListening: inputConfig?.isListening ?? false,
                                isVoiceConversationActive: inputConfig?.isVoiceConversationActive ?? false,
                                maxWidth: constraints.maxWidth,
                                brightness: activeBrightness,
                                onWrite: onToggleSearch,
                                onNavigate: onToggleSearch,
                              ),
                              if (showNavigationCapsule) const SizedBox(height: 4),
                            ],
                          ],
                        ),
                      ),
                      if (showNavigationCapsule) dock,
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Botón compacto para contraer o expandir la barra de escritura contextual del dock.
class _InputToggle extends StatelessWidget {
  const _InputToggle({required this.expanded, required this.onTap});
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onTap,
    tooltip: expanded ? 'Cerrar escritura' : 'Escribir o buscar',
    constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
    icon: NanoGlyph(
      type: expanded ? NanoGlyphType.chevronDown : NanoGlyphType.search,
      size: 19,
      color: Theme.of(context).colorScheme.primary,
    ),
  );
}
