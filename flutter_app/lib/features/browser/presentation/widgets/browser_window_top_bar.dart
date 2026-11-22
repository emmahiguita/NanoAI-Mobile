// QUÉ: Barra superior estilo Safari iOS para el navegador web de Nano AI.
// CÓMO: Incluye Omnibox responsivo con expansión al 100% en edición, soporte HTTP/HTTPS y controles iOS.
// POR QUÉ: Evita malformaciones de ancho, recortes toscos y maximiza el espacio útil de la barra (< 180 líneas).

import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../../../../core/performance/nano_device_performance_tier.dart';
import '../../domain/browser_tab_model.dart';
import 'browser_display_mode.dart';
import 'browser_icon_button.dart';
import 'browser_options_button.dart';
import 'browser_view_mode_button.dart';
import 'browser_window_omnibox.dart';

class BrowserWindowTopBar extends StatefulWidget {
  final BrowserTabModel activeTab;
  final int tabCount;
  final BrowserDisplayMode displayMode;
  final InAppWebViewController? controller;
  final VoidCallback onBack, onForward, onReload;
  final ValueChanged<BuildContext> onOpenOptionsMenu;
  final VoidCallback? onExit, onMinimize, onMaximize, onClose, onStop;
  final ValueChanged<String> onNavigate;
  final ValueChanged<BrowserDisplayMode> onDisplayMode;

  const BrowserWindowTopBar({
    super.key,
    required this.activeTab,
    required this.tabCount,
    required this.displayMode,
    required this.controller,
    required this.onBack,
    required this.onForward,
    required this.onReload,
    required this.onOpenOptionsMenu,
    required this.onNavigate,
    required this.onDisplayMode,
    this.onExit,
    this.onMinimize,
    this.onMaximize,
    this.onClose,
    this.onStop,
  });

  @override
  State<BrowserWindowTopBar> createState() => _BrowserWindowTopBarState();
}

class _BrowserWindowTopBarState extends State<BrowserWindowTopBar> {
  bool _isEditingAddress = false;

  /// La barra usa el ancho que recibe del contenedor del navegador.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;

    final useBlur = NanoDevicePerformanceTier.instance.allowDockBackdropBlur;
    final bg = isDark
        ? theme.colorScheme.surface.withValues(alpha: useBlur ? 0.62 : 0.96)
        : theme.colorScheme.surfaceContainerHigh.withValues(
            alpha: useBlur ? 0.72 : 0.96,
          );

    final barContent = ColoredBox(
      color: bg,
      child: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 520;
            final showForward = isWide || widget.activeTab.canGoForward;
            final backAction = widget.activeTab.canGoBack
                ? widget.onBack
                : (widget.onExit ?? widget.onBack);

            final address = BrowserWindowOmnibox(
              url: widget.activeTab.url,
              title: widget.activeTab.title,
              siteColor: theme.colorScheme.primary,
              isLandscape: isWide,
              isLoading: widget.activeTab.isLoading,
              progress: widget.activeTab.progress,
              onSubmitted: widget.onNavigate,
              onReload: widget.onReload,
              onEditingChanged: (editing) {
                if (mounted && _isEditingAddress != editing) {
                  setState(() => _isEditingAddress = editing);
                }
              },
              onStop: widget.controller == null ? null : widget.onStop,
            );

            return Padding(
              padding: EdgeInsets.only(
                left: 4,
                right: 4,
                top: isLandscape ? 2 : 4,
                bottom: isLandscape ? 2 : 4,
              ),
              child: _buildAddressRow(
                address: address,
                backAction: backAction,
                showForward: showForward,
                isWide: isWide,
              ),
            );
          },
        ),
      ),
    );

    // En Android ≤ 8 GB evita BackdropFilter sigma=24 sobre la superficie de WebView.
    return ClipRect(
      child: useBlur
          ? BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
              child: barContent,
            )
          : barContent,
    );
  }

  /// Conserva montado el editor al cambiar los controles de navegación.
  Widget _buildAddressRow({
    required Widget address,
    required VoidCallback backAction,
    required bool showForward,
    required bool isWide,
  }) {
    return Row(
      children: [
        if (!_isEditingAddress) ...[
          BrowserIconButton(
            icon: CupertinoIcons.chevron_left,
            label: 'Atrás',
            onPressed: backAction,
          ),
          if (showForward)
            BrowserIconButton(
              icon: CupertinoIcons.chevron_right,
              label: 'Adelante',
              onPressed: widget.activeTab.canGoForward
                  ? widget.onForward
                  : null,
            ),
          const SizedBox(width: 4),
        ],
        Expanded(key: const ValueKey('browser-address'), child: address),
        if (_isEditingAddress)
          IconButton(
            tooltip: 'Cancelar edición',
            icon: const Icon(CupertinoIcons.xmark, size: 19),
            onPressed: () {
              FocusScope.of(context).unfocus();
              setState(() => _isEditingAddress = false);
            },
          )
        else ...[
          SizedBox(width: isWide ? 4 : 2),
          if (isWide)
            BrowserIconButton(
              icon: Icons.vertical_split_rounded,
              label: 'Vista dividida (2 pestañas)',
              onPressed: () =>
                  widget.onDisplayMode(BrowserDisplayMode.splitView),
            ),
          BrowserViewModeButton(
            mode: widget.displayMode,
            tabCount: widget.tabCount,
            onSelected: widget.onDisplayMode,
          ),
          BrowserOptionsButton(onOpen: widget.onOpenOptionsMenu),
        ],
      ],
    );
  }
}
