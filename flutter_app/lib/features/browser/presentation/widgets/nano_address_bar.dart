// nano_address_bar.dart — Barra de direcciones Material 3 Expressive para Nano Browser.
// QUÉ/POR QUÉ: Cápsula limpia sin doble contorno ni altura rígida (< 200 líneas).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../domain/browser_url_resolver.dart';
import 'browser_address_formatter.dart';
import 'browser_address_label.dart';

class NanoAddressBar extends StatefulWidget {
  final String url, title;
  final Widget? trailing;
  final ValueChanged<String> onSubmitted;
  final ValueChanged<bool>? onEditingChanged;
  final VoidCallback? onCancel;

  const NanoAddressBar({
    super.key,
    required this.url,
    this.title = '',
    this.trailing,
    required this.onSubmitted,
    this.onEditingChanged,
    this.onCancel,
  });

  @override
  State<NanoAddressBar> createState() => _NanoAddressBarState();
}

class _NanoAddressBarState extends State<NanoAddressBar> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;
  bool _isEditing = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.url);
    _focusNode = FocusNode()..addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(covariant NanoAddressBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isEditing && widget.url != oldWidget.url) {
      _controller.text = widget.url;
    }
  }

  void _onFocusChange() {
    if (!mounted) return;
    if (_focusNode.hasFocus && !_isEditing) {
      _begin();
    } else if (!_focusNode.hasFocus && _isEditing) {
      _finish();
    }
    setState(() {});
  }

  void _begin() {
    HapticFeedback.selectionClick();
    _controller.value = TextEditingValue(
      text: widget.url,
      selection: TextSelection(baseOffset: 0, extentOffset: widget.url.length),
    );
    setState(() => _isEditing = true);
    widget.onEditingChanged?.call(true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _isEditing && !_focusNode.hasFocus) {
        _focusNode.requestFocus();
      }
    });
  }

  void _finish() {
    setState(() => _isEditing = false);
    _focusNode.unfocus();
    widget.onEditingChanged?.call(false);
  }

  void _submit() {
    final input = _controller.text.trim();
    _finish();
    if (input.isNotEmpty) {
      HapticFeedback.lightImpact();
      widget.onSubmitted(BrowserUrlResolver.resolveUrl(input));
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final secInfo = BrowserAddressFormatter.parse(widget.url);
    final background = theme.colorScheme.surfaceContainerHighest.withValues(
      alpha: isDark ? 0.55 : 0.72,
    );
    final foreground = theme.colorScheme.onSurface;

    // Cápsula Material 3 Expressive: sin altura máxima rígida para no recortar
    // con fuente ampliada en Samsung/POCO/OPPO.
    final borderColor = _isEditing
        ? theme.colorScheme.outline.withValues(alpha: isDark ? 0.50 : 0.42)
        : theme.colorScheme.outlineVariant.withValues(alpha: isDark ? 0.32 : 0.40);

    return TextSelectionTheme(
      data: TextSelectionThemeData(
        selectionColor: theme.colorScheme.primary.withValues(alpha: 0.25),
        cursorColor: theme.colorScheme.primary,
      ),
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 160),
        constraints: const BoxConstraints(minHeight: 38),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: borderColor, width: _isEditing ? 1.0 : 0.75),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const SizedBox(width: 10),
            BrowserAddressLabel.buildIcon(
              isEditing: _isEditing,
              info: secInfo,
              activeColor: theme.colorScheme.onSurfaceVariant,
              isDark: isDark,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _isEditing
                  ? TextField(
                      controller: _controller,
                      focusNode: _focusNode,
                      maxLines: 1,
                      textAlignVertical: TextAlignVertical.center,
                      keyboardType: TextInputType.url,
                      textInputAction: TextInputAction.go,
                      autocorrect: false,
                      enableSuggestions: false,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: foreground,
                        letterSpacing: -0.2,
                      ),
                      // El TextField NO dibuja bordes para evitar doble contorno
                      decoration: BrowserAddressLabel.buildInputDecoration(
                        isDark: isDark,
                      ),
                      onSubmitted: (_) => _submit(),
                    )
                  : Semantics(
                      button: true,
                      label: 'Editar dirección: ${widget.url}',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: _begin,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: BrowserAddressLabel(info: secInfo, isDark: isDark),
                        ),
                      ),
                    ),
            ),
            if (_isEditing)
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: _controller,
                builder: (context, value, _) {
                  if (value.text.isEmpty) return const SizedBox.shrink();
                  return BrowserAddressLabel.buildClearButton(
                    isDark: isDark,
                    onClear: () {
                      _controller.clear();
                      _focusNode.requestFocus();
                    },
                  );
                },
              ),
            if (!_isEditing && widget.trailing != null) widget.trailing!,
            const SizedBox(width: 2),
          ],
        ),
      ),
    );
  }
}
