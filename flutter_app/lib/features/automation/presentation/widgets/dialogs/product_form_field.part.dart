part of 'product_form_fields.dart';

/// Campo iOS con etiqueta persistente externa, foco animado y error inline.
class ProductFormField extends StatefulWidget {
  const ProductFormField({
    super.key,
    required this.controller,
    required this.label,
    required this.hint,
    required this.enabled,
    this.focusNode,
    this.errorText,
    this.prefix,
    this.integer = false,
    this.maxLines = 1,
    this.textInputAction,
    this.capitalization = TextCapitalization.sentences,
  });

  final TextEditingController controller;
  final String label, hint;
  final String? errorText, prefix;
  final bool enabled, integer;
  final int maxLines;
  final FocusNode? focusNode;
  final TextInputAction? textInputAction;
  final TextCapitalization capitalization;

  @override
  State<ProductFormField> createState() => _ProductFormFieldState();
}

class _ProductFormFieldState extends State<ProductFormField> {
  static final _wholeNumber = RegExp(r'^[0-9]*$');
  static final _integerInput = TextInputFormatter.withFunction(
    (previous, next) => _wholeNumber.hasMatch(next.text) ? next : previous,
  );

  FocusNode? _ownedFocus;
  bool _hasFocus = false;

  FocusNode get _node => widget.focusNode ?? (_ownedFocus ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _node.addListener(_onFocusChange);
    _hasFocus = _node.hasFocus;
  }

  @override
  void didUpdateWidget(covariant ProductFormField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _ownedFocus)?.removeListener(_onFocusChange);
      _node.addListener(_onFocusChange);
      _hasFocus = _node.hasFocus;
    }
  }

  void _onFocusChange() {
    if (mounted && _hasFocus != _node.hasFocus) {
      setState(() => _hasFocus = _node.hasFocus);
    }
  }

  @override
  void dispose() {
    _node.removeListener(_onFocusChange);
    _ownedFocus?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final colors = Theme.of(context).colorScheme;
    final hasError = widget.errorText != null;
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final duration = disableAnim
        ? Duration.zero
        : const Duration(milliseconds: 170);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedDefaultTextStyle(
            duration: duration,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: hasError
                  ? colors.error
                  : _hasFocus
                  ? visual.accent
                  : visual.textMuted,
            ),
            child: Text(widget.label),
          ),
          TextField(
            controller: widget.controller,
            focusNode: _node,
            enabled: widget.enabled,
            minLines: widget.maxLines > 1 ? 2 : 1,
            maxLines: widget.maxLines > 1 ? 5 : 1,
            textCapitalization: widget.capitalization,
            cursorColor: visual.accent,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: visual.text,
              height: 1.35,
            ),
            keyboardType: widget.integer
                ? TextInputType.number
                : widget.maxLines > 1
                ? TextInputType.multiline
                : TextInputType.text,
            textInputAction:
                widget.textInputAction ??
                (widget.maxLines > 1
                    ? TextInputAction.newline
                    : TextInputAction.next),
            inputFormatters: widget.integer ? [_integerInput] : null,
            decoration: InputDecoration(
              isDense: true,
              filled: false,
              fillColor: Colors.transparent,
              hoverColor: Colors.transparent,
              hintText: widget.hint,
              hintStyle: TextStyle(
                fontSize: 14,
                color: visual.textMuted.withValues(alpha: 0.58),
              ),
              prefixText: widget.prefix,
              prefixStyle: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: visual.textMuted,
              ),
              contentPadding: const EdgeInsets.only(top: 4, bottom: 2),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              disabledBorder: InputBorder.none,
              errorBorder: InputBorder.none,
              focusedErrorBorder: InputBorder.none,
            ),
          ),
          AnimatedSize(
            duration: duration,
            curve: Curves.easeOutCubic,
            child: hasError
                ? Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        widget.errorText!,
                        style: TextStyle(fontSize: 12, color: colors.error),
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}
