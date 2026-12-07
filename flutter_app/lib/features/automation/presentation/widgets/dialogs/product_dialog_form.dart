import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';

import '../../automation_visual_theme.dart';
import 'product_category_selector.dart';
import 'product_dialog_attachments_list.dart';
import 'product_form_fields.dart';
import 'product_media_picker.dart';

part 'product_dialog_media_section.part.dart';
part 'product_dialog_form_sections.part.dart';

/// Organiza la ficha comercial (Producto o Servicio) y mantiene sus campos accesibles con teclado.
class ProductDialogForm extends StatefulWidget {
  const ProductDialogForm({
    super.key,
    required this.name,
    required this.details,
    required this.price,
    required this.stock,
    required this.sku,
    required this.category,
    required this.variants,
    required this.contact,
    required this.isAvailable,
    required this.isService,
    required this.isBasePrice,
    required this.onAvailabilityChanged,
    required this.onTypeChanged,
    required this.onBasePriceChanged,
    this.imagePath,
    this.mediaPaths = const [],
    this.attachmentPaths = const [],
    required this.onPickMedia,
    required this.onRemoveMedia,
    required this.onAddExtraMedia,
    required this.onRemoveExtraMedia,
    required this.onAddAttachments,
    required this.onRemoveAttachment,
    this.error,
    this.errorField,
    this.isSaving = false,
    this.scrollable = true,
  });

  final TextEditingController name, details, price, stock, sku, category, variants, contact;
  final bool isAvailable, isService, isBasePrice, isSaving, scrollable;
  final ValueChanged<bool> onAvailabilityChanged, onTypeChanged, onBasePriceChanged;
  final String? imagePath, error, errorField;
  final List<String> mediaPaths, attachmentPaths;
  final VoidCallback onPickMedia, onRemoveMedia, onAddExtraMedia, onAddAttachments;
  final ValueChanged<String> onRemoveExtraMedia, onRemoveAttachment;

  @override
  State<ProductDialogForm> createState() => _ProductDialogFormState();
}

class _ProductDialogFormState extends State<ProductDialogForm> {
  final _focus = {
    'name': FocusNode(debugLabel: 'Nombre comercial'),
    'price': FocusNode(debugLabel: 'Precio'),
    'stock': FocusNode(debugLabel: 'Stock o cupos'),
  };
  final _saveError = GlobalKey();

  @override
  void didUpdateWidget(covariant ProductDialogForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.error == null ||
        (oldWidget.error == widget.error && oldWidget.errorField == widget.errorField)) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.error == null || widget.isSaving) return;
      final field = _focus[widget.errorField];
      final target = field?.context ?? _saveError.currentContext;
      if (target != null) Scrollable.ensureVisible(target, alignment: 0.18);
      field?.requestFocus();
    });
  }

  @override
  void dispose() {
    for (final field in _focus.values) {
      field.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final enabled = !widget.isSaving;
    final content = Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        NanoSpacing.md, NanoSpacing.md, NanoSpacing.md, NanoSpacing.lg,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.error != null && !_focus.containsKey(widget.errorField))
                ProductFormError(key: _saveError, message: widget.error!),
              ...buildProductInfoPriceContactSections(
                visual: visual,
                name: widget.name,
                category: widget.category,
                details: widget.details,
                price: widget.price,
                stock: widget.stock,
                sku: widget.sku,
                variants: widget.variants,
                contact: widget.contact,
                isService: widget.isService,
                isBasePrice: widget.isBasePrice,
                onTypeChanged: widget.onTypeChanged,
                onBasePriceChanged: widget.onBasePriceChanged,
                enabled: enabled,
                nameFocus: _focus['name'],
                priceFocus: _focus['price'],
                stockFocus: _focus['stock'],
                nameError: _errorFor('name'),
                priceError: _errorFor('price'),
                stockError: _errorFor('stock'),
              ),
              const SizedBox(height: 20),
              buildProductMediaVisibilitySection(
                visual: visual,
                enabled: enabled,
                imagePath: widget.imagePath,
                mediaPaths: widget.mediaPaths,
                attachmentPaths: widget.attachmentPaths,
                isAvailable: widget.isAvailable,
                onPickMedia: widget.onPickMedia,
                onRemoveMedia: widget.onRemoveMedia,
                onAddExtraMedia: widget.onAddExtraMedia,
                onRemoveExtraMedia: widget.onRemoveExtraMedia,
                onAddAttachments: widget.onAddAttachments,
                onRemoveAttachment: widget.onRemoveAttachment,
                onAvailabilityChanged: widget.onAvailabilityChanged,
              ),
            ],
          ),
        ),
      ),
    );
    if (!widget.scrollable) return content;
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: content,
    );
  }

  String? _errorFor(String field) => widget.errorField == field ? widget.error : null;
}
