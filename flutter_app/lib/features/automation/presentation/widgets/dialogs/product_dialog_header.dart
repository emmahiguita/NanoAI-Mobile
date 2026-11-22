import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';

import '../../automation_visual_theme.dart';

/// Barra superior compacta estilo iOS para creación o edición de productos.
class ProductDialogHeader extends StatelessWidget {
  const ProductDialogHeader({
    super.key,
    required this.isEditing,
    required this.onClose,
    this.onSave,
    this.isSaving = false,
  });

  final bool isEditing, isSaving;
  final VoidCallback onClose;
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680 + NanoSpacing.xxl),
        child: SizedBox(
          height: 52,
          child: Row(
            children: [
              BackButton(
                color: visual.text,
                onPressed: isSaving ? null : onClose,
              ),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    isEditing ? 'Editar producto' : 'Nuevo producto',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                      color: visual.text,
                    ),
                  ),
                ),
              ),
              if (onSave != null)
                TextButton(
                  onPressed: isSaving ? null : onSave,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(56, 44),
                    foregroundColor: visual.accent,
                  ),
                  child: isSaving
                      ? SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: visual.accent,
                          ),
                        )
                      : const Text(
                          'Guardar',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                )
              else
                const SizedBox(width: 48),
            ],
          ),
        ),
      ),
    );
  }
}
