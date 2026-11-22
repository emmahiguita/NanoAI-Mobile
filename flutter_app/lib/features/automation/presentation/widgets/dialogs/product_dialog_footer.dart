import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nanoai/core/theme/design_tokens.dart';

import '../../automation_visual_theme.dart';

/// Barra inferior fija con jerarquía clara y microinteracción de pulsación.
class ProductDialogFooter extends StatefulWidget {
  const ProductDialogFooter({
    super.key,
    required this.isEditing,
    required this.onCancel,
    required this.onSave,
    this.isSaving = false,
  });

  final bool isEditing, isSaving;
  final VoidCallback onCancel, onSave;

  @override
  State<ProductDialogFooter> createState() => _ProductDialogFooterState();
}

class _ProductDialogFooterState extends State<ProductDialogFooter> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    const radius = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(12)),
    );
    const minimum = Size(0, 48);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
          NanoSpacing.lg,
          NanoSpacing.sm,
          NanoSpacing.lg,
          NanoSpacing.md,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: widget.isSaving ? null : widget.onCancel,
                    style: OutlinedButton.styleFrom(
                      minimumSize: minimum,
                      shape: radius,
                      side: BorderSide(color: visual.line),
                      foregroundColor: visual.text,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    child: const Text(
                      'Cancelar',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: NanoSpacing.sm),
                Expanded(
                  flex: 2,
                  child: AnimatedScale(
                    scale: _pressed && !widget.isSaving ? 0.98 : 1.0,
                    duration: disableAnim
                        ? Duration.zero
                        : const Duration(milliseconds: 120),
                    curve: Curves.easeOutCubic,
                    child: Listener(
                      onPointerDown: (_) => setState(() => _pressed = true),
                      onPointerUp: (_) => setState(() => _pressed = false),
                      onPointerCancel: (_) => setState(() => _pressed = false),
                      child: FilledButton(
                        onPressed: widget.isSaving
                            ? null
                            : () {
                                HapticFeedback.lightImpact();
                                widget.onSave();
                              },
                        style: FilledButton.styleFrom(
                          minimumSize: minimum,
                          shape: radius,
                          backgroundColor: Theme.of(context).colorScheme.primary,
                          foregroundColor: Theme.of(context).colorScheme.onPrimary,
                          disabledBackgroundColor: Theme.of(context)
                              .colorScheme
                              .primary
                              .withValues(alpha: 0.45),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                        ),
                        child: Semantics(
                          liveRegion: widget.isSaving,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (widget.isSaving) ...[
                                const SizedBox.square(
                                  dimension: 15,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(width: 8),
                              ],
                              Flexible(
                                child: Text(
                                  widget.isSaving
                                      ? 'Guardando…'
                                      : widget.isEditing
                                      ? 'Guardar cambios'
                                      : 'Agregar al catálogo',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
