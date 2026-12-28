import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nanoai/core/theme/nano_icons.dart';
import 'package:nanoai/core/widgets/glass_surface.dart';

/// Barra de búsqueda tipo píldora de cristal sin contornos internos.
class BusinessLibrarySearchBar extends StatefulWidget {
  final String query;
  final bool isDark;
  final ValueChanged<String> onQuery;
  final String placeholder;
  final EdgeInsetsGeometry padding;

  const BusinessLibrarySearchBar({
    super.key,
    required this.query,
    required this.isDark,
    required this.onQuery,
    this.placeholder = 'Buscar documentos...',
    this.padding = const EdgeInsets.fromLTRB(16, 2, 16, 4),
  });

  @override
  State<BusinessLibrarySearchBar> createState() =>
      _BusinessLibrarySearchBarState();
}

class _BusinessLibrarySearchBarState extends State<BusinessLibrarySearchBar> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.query,
  );

  @override
  void didUpdateWidget(covariant BusinessLibrarySearchBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.query != _controller.text) {
      _controller.value = TextEditingValue(
        text: widget.query,
        selection: TextSelection.collapsed(offset: widget.query.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasQuery = _controller.text.isNotEmpty;

    return Padding(
      padding: widget.padding,
      child: GlassSurface(
        radius: 22,
        borderWidth: 0,
        depth: 0,
        interactive: false,
        padding: EdgeInsets.zero,
        child: TextField(
          controller: _controller,
          onChanged: (value) {
            setState(() {});
            widget.onQuery(value);
          },
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => FocusScope.of(context).unfocus(),
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: scheme.onSurface,
          ),
          decoration: InputDecoration(
            hintText: widget.placeholder,
            hintStyle: TextStyle(
              fontSize: 13,
              color: scheme.onSurfaceVariant,
            ),
            isDense: true,
            filled: false,
            fillColor: Colors.transparent,
            hoverColor: Colors.transparent,
            prefixIcon: Icon(
              NanoIcons.search,
              size: 17,
              color: hasQuery ? scheme.primary : scheme.onSurfaceVariant,
            ),
            prefixIconConstraints: const BoxConstraints(
              minWidth: 34,
              minHeight: 34,
            ),
            suffixIcon: hasQuery
                ? IconButton(
                    tooltip: 'Limpiar búsqueda',
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      _controller.clear();
                      setState(() {});
                      widget.onQuery('');
                    },
                    icon: Icon(
                      NanoIcons.closeCircle,
                      size: 16,
                      color: scheme.onSurfaceVariant,
                    ),
                  )
                : null,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 8,
            ),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            disabledBorder: InputBorder.none,
            errorBorder: InputBorder.none,
            focusedErrorBorder: InputBorder.none,
          ),
        ),
      ),
    );
  }
}
