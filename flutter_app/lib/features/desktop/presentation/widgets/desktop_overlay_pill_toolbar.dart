import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/features/desktop/presentation/widgets/desktop_overlay_pill_button.dart';
import 'package:nanoai/features/desktop/presentation/widgets/desktop_stream_chrome.dart';

/// Barra flotante translúcida en píldora con los 7 controles rápidos del
/// escritorio remoto (dock de herramientas, PiP, pantalla completa, cerrar,
/// rotar orientación, modo de ajuste y zoom).
class DesktopOverlayPillToolbar extends StatelessWidget {
  final NanoColors colors;
  final bool isExpanded;
  final bool isLandscape;
  final DesktopFitMode fitMode;
  final bool dockOpen;
  final VoidCallback onToolsToggle;
  final VoidCallback onMinimize;
  final VoidCallback onFullscreen;
  final VoidCallback onClose;
  final VoidCallback onRotate;
  final VoidCallback onAspectModeToggle;
  final VoidCallback onZoomIn;

  const DesktopOverlayPillToolbar({
    super.key,
    required this.colors,
    required this.isExpanded,
    required this.isLandscape,
    required this.fitMode,
    required this.dockOpen,
    required this.onToolsToggle,
    required this.onMinimize,
    required this.onFullscreen,
    required this.onClose,
    required this.onRotate,
    required this.onAspectModeToggle,
    required this.onZoomIn,
  });

  @override
  Widget build(BuildContext context) {
    final activeColor = colors.chromeActive;
    const pillH = 38.0;
    const btnSz = 30.0;
    const iconSz = 17.0;

    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          height: pillH,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          decoration: BoxDecoration(
            color: const Color(0xE00A0F1D),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.white12, width: 0.8),
            boxShadow: const [
              BoxShadow(
                color: Colors.black87,
                blurRadius: 18,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              DesktopOverlayPillButton(
                icon: Icons.drag_indicator_rounded,
                tooltip: 'Herramientas y Teclas',
                selected: dockOpen,
                activeColor: activeColor,
                size: btnSz,
                iconSize: iconSz,
                onTap: onToolsToggle,
              ),
              const DesktopOverlayPillDivider(height: 14),
              DesktopOverlayPillButton(
                icon: Icons.remove_rounded,
                tooltip: 'Minimizar a PiP',
                activeColor: activeColor,
                size: btnSz,
                iconSize: iconSz,
                onTap: onMinimize,
              ),
              DesktopOverlayPillButton(
                icon: isExpanded
                    ? Icons.fullscreen_exit_rounded
                    : Icons.fullscreen_rounded,
                tooltip: isExpanded ? 'Vista Normal' : 'Pantalla Completa',
                selected: isExpanded,
                activeColor: activeColor,
                size: btnSz,
                iconSize: iconSz,
                onTap: onFullscreen,
              ),
              DesktopOverlayPillButton(
                icon: Icons.close_rounded,
                tooltip: 'Cerrar / Salir',
                activeColor: activeColor,
                size: btnSz,
                iconSize: iconSz,
                onTap: onClose,
              ),
              const DesktopOverlayPillDivider(height: 14),
              DesktopOverlayPillButton(
                icon: Icons.screen_rotation_rounded,
                tooltip: isLandscape
                    ? 'Cambiar a Vertical'
                    : 'Cambiar a Horizontal',
                selected: isLandscape,
                activeColor: activeColor,
                size: btnSz,
                iconSize: iconSz,
                onTap: onRotate,
              ),
              DesktopOverlayPillButton(
                icon: Icons.fit_screen_rounded,
                tooltip: switch (fitMode) {
                  DesktopFitMode.fit => 'Ajuste: Proporcional',
                  DesktopFitMode.fill => 'Ajuste: Llenar Completo',
                  DesktopFitMode.native1to1 => 'Ajuste: 1:1 Nativo',
                },
                selected: fitMode == DesktopFitMode.fill,
                activeColor: activeColor,
                size: btnSz,
                iconSize: iconSz,
                onTap: onAspectModeToggle,
              ),
              DesktopOverlayPillButton(
                icon: Icons.add_rounded,
                tooltip: 'Acercar Zoom',
                activeColor: activeColor,
                size: btnSz,
                iconSize: iconSz,
                onTap: onZoomIn,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
