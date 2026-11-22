import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/features/desktop/presentation/widgets/desktop_overlay_hamburger_button.dart';
import 'package:nanoai/features/desktop/presentation/widgets/desktop_overlay_pill_toolbar.dart';
import 'package:nanoai/features/desktop/presentation/widgets/desktop_stream_chrome.dart';

/// Barra superior animada del escritorio remoto que agrupa el botón hamburguesa
/// y la píldora de controles con scroll horizontal seguro en vertical y horizontal.
class DesktopOverlayTopBar extends StatelessWidget {
  final NanoColors colors;
  final bool hidden;
  final Duration animDuration;
  final double topInset;
  final double horizontalLeft;
  final double horizontalRight;
  final bool isExpanded;
  final bool isLandscape;
  final DesktopFitMode fitMode;
  final bool dockOpen;
  final VoidCallback onMore;
  final VoidCallback onToolsToggle;
  final VoidCallback? onMinimize;
  final VoidCallback? onFullscreen;
  final VoidCallback onBack;
  final VoidCallback? onRotate;
  final VoidCallback? onAspectModeToggle;
  final VoidCallback onZoomIn;

  const DesktopOverlayTopBar({
    super.key,
    required this.colors,
    required this.hidden,
    required this.animDuration,
    required this.topInset,
    required this.horizontalLeft,
    required this.horizontalRight,
    required this.isExpanded,
    required this.isLandscape,
    required this.fitMode,
    required this.dockOpen,
    required this.onMore,
    required this.onToolsToggle,
    this.onMinimize,
    this.onFullscreen,
    required this.onBack,
    this.onRotate,
    this.onAspectModeToggle,
    required this.onZoomIn,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedPositioned(
      duration: animDuration,
      curve: Curves.easeOutCubic,
      top: hidden ? -100 : topInset,
      left: 0,
      right: 0,
      child: Padding(
        padding: EdgeInsets.only(left: horizontalLeft, right: horizontalRight),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            DesktopOverlayHamburgerButton(
              accent: colors.chromeActive,
              compact: true,
              onTap: () {
                HapticFeedback.lightImpact();
                onMore();
              },
            ),
            const SizedBox(width: 8),
            Flexible(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: DesktopOverlayPillToolbar(
                  colors: colors,
                  isExpanded: isExpanded,
                  isLandscape: isLandscape,
                  fitMode: fitMode,
                  dockOpen: dockOpen,
                  onToolsToggle: onToolsToggle,
                  onMinimize: () {
                    HapticFeedback.lightImpact();
                    onMinimize?.call();
                  },
                  onFullscreen: () {
                    HapticFeedback.mediumImpact();
                    onFullscreen?.call();
                  },
                  onClose: () {
                    HapticFeedback.lightImpact();
                    onBack();
                  },
                  onRotate: () {
                    HapticFeedback.lightImpact();
                    onRotate?.call();
                  },
                  onAspectModeToggle: () {
                    HapticFeedback.lightImpact();
                    onAspectModeToggle?.call();
                  },
                  onZoomIn: () {
                    HapticFeedback.lightImpact();
                    onZoomIn();
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
