// QUÉ: Pastilla de pestaña individual estilo iOS Safari y Chrome Desktop para Nano Browser.
// CÓMO: Favicon, título recortado, indicador de sonido activo estilo laptop y cierre táctil.
// POR QUÉ: Mantiene la cápsula compacta con acciones táctiles separadas.

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nanoai/main.dart';
import '../../domain/browser_tab_model.dart';
import 'browser_site_theme.dart';

class BrowserWindowTabPill extends StatelessWidget {
  final BrowserTabModel tab;
  final bool isSelected;
  final bool isDark;
  final bool isLandscape;
  final double visualHeight, touchSize;
  final bool canClose;
  final ValueChanged<String> onSelectTab;
  final ValueChanged<String> onCloseTab;

  const BrowserWindowTabPill({
    super.key,
    required this.tab,
    required this.isSelected,
    required this.isDark,
    required this.isLandscape,
    required this.visualHeight,
    required this.touchSize,
    required this.canClose,
    required this.onSelectTab,
    required this.onCloseTab,
  });

  /// Conserva el contorno visible y separa las acciones de seleccionar y cerrar.
  @override
  Widget build(BuildContext context) {
    final title = tab.title.trim().isEmpty ? 'Nueva pestaña' : tab.title.trim();
    final radius = BorderRadius.circular(isLandscape ? 8 : 12);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);

    final capsule = AnimatedContainer(
      duration: duration,
      height: visualHeight,
      width: double.infinity,
      decoration: BoxDecoration(
        color: isSelected
            ? (isDark ? Colors.white.withValues(alpha: 0.14) : Colors.white)
            : (isDark
                  ? Colors.white.withValues(alpha: 0.04)
                  : Colors.black.withValues(alpha: 0.03)),
        borderRadius: radius,
      ),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        Center(child: capsule),
        Material(
          color: Colors.transparent,
          borderRadius: radius,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Semantics(
                  button: true,
                  selected: isSelected,
                  label: title,
                  child: InkWell(
                    borderRadius: radius,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      onSelectTab(tab.id);
                    },
                    child: ExcludeSemantics(child: _label(title)),
                  ),
                ),
              ),
              if (canClose) _closeButton(title, radius),
            ],
          ),
        ),
      ],
    );
  }

  /// Conserva favicon, título y estado de audio dentro del área de selección sin saturar la pastilla.
  Widget _label(String title) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 6, end: 3),
      child: Row(
        children: [
          BrowserSiteTheme.buildFavicon(tab.url, size: isLandscape ? 12 : 15),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: isLandscape ? 11 : 12.5,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                color: isSelected
                    ? (isDark ? Colors.white : const Color(0xFF0F172A))
                    : (isDark ? Colors.white70 : const Color(0xFF475569)),
              ),
            ),
          ),
          // Indicador de audio activo con pausa rápida al tocar (estilo laptop):
          ValueListenableBuilder<int>(
            valueListenable: audioHandler.audibleRevision,
            builder: (context, _, __) {
              if (!audioHandler.isTabAudible(tab.id)) {
                return const SizedBox.shrink();
              }
              return Tooltip(
                message: audioHandler.activeSourceId == tab.id
                    ? 'Pausar audio de la pestaña'
                    : 'Ir a la pestaña que reproduce',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    if (audioHandler.activeSourceId != tab.id) {
                      onSelectTab(tab.id);
                    } else {
                      audioHandler.pause();
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    child: Icon(
                      CupertinoIcons.speaker_2_fill,
                      size: isLandscape ? 12 : 14,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  /// Da al cierre su propia área táctil y un nombre para el lector de pantalla.
  Widget _closeButton(String title, BorderRadius radius) => Tooltip(
    message: 'Cerrar pestaña: $title',
    child: SizedBox.square(
      dimension: touchSize,
      child: InkWell(
        borderRadius: radius,
        onTap: () {
          HapticFeedback.lightImpact();
          onCloseTab(tab.id);
        },
        child: Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: Builder(
              builder: (context) => Icon(
                CupertinoIcons.xmark,
                size: isLandscape ? 12 : 14,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
