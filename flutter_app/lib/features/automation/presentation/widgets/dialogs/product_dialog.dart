// product_dialog.dart
//
// QUÉ HACE:
// Diálogo modal profesional para creación y edición de productos y servicios del catálogo.
//
// CÓMO FUNCIONA:
// - Soporta productos físicos y servicios cotizables ("Desde $X"), con copia persistente
//   de imágenes, videos y documentos técnicos fuera de `/cache/`.
// - Barra inferior fija adaptable al teclado con 'Cancelar' y 'Guardar'.

library;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../../engine/business/business_facts.dart';
import '../../../engine/business/store_media_storage.dart';
import '../../automation_visual_theme.dart';
import 'product_dialog_footer.dart';
import 'product_dialog_form.dart';
import 'product_dialog_header.dart';

part 'product_dialog_actions.part.dart';

class ProductDialog extends StatefulWidget {
  const ProductDialog({super.key, this.initial});
  final BusinessProduct? initial;

  /// Abre el editor de producto o servicio en pantalla completa sobre la navegación raíz.
  static Future<BusinessProduct?> show(BuildContext context, {BusinessProduct? initial}) =>
      Navigator.of(context, rootNavigator: true).push<BusinessProduct>(
        MaterialPageRoute(builder: (_) => ProductDialog(initial: initial)),
      );

  @override
  State<ProductDialog> createState() => _ProductDialogState();
}

class _ProductDialogState extends State<ProductDialog> {
  late final TextEditingController _name, _details, _price, _stock, _sku, _category, _variants, _contact;
  late bool _isAvailable, _isService, _isBasePrice;
  bool _isSaving = false;
  String? _imagePath, _error, _errorField;
  late List<String> _mediaPaths, _attachmentPaths;

  @override
  void initState() {
    super.initState();
    final p = widget.initial;
    _name = TextEditingController(text: p?.name ?? '');
    _details = TextEditingController(text: p?.details ?? '');
    _price = TextEditingController(text: p?.price.toString() ?? '');
    _stock = TextEditingController(text: p?.stock?.toString() ?? '');
    _sku = TextEditingController(text: p?.sku ?? '');
    _category = TextEditingController(text: p?.category ?? '');
    _variants = TextEditingController(text: p?.variants.join(', ') ?? '');
    _contact = TextEditingController(text: p?.contact ?? '');
    _isAvailable = p?.isAvailable ?? true;
    _isService = p?.treatsAsService ?? false;
    _isBasePrice = p?.isBaseQuotePrice ?? false;
    _imagePath = p?.imagePath;
    _mediaPaths = List<String>.from(p?.mediaPaths ?? const []);
    _attachmentPaths = List<String>.from(p?.attachmentPaths ?? const []);
  }

  @override
  void dispose() {
    for (final c in [_name, _details, _price, _stock, _sku, _category, _variants, _contact]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickMedia() async {
    final path = await _pickProductMediaWithSource(context);
    if (mounted && path != null) setState(() => _imagePath = path);
  }

  Future<void> _pickExtraMedia() async {
    final paths = await _pickExtraProductMediaFiles();
    if (mounted && paths.isNotEmpty) setState(() => _appendUnique(_mediaPaths, paths));
  }

  Future<void> _pickAttachments() async {
    final paths = await _pickProductAttachmentFiles();
    if (mounted && paths.isNotEmpty) setState(() => _appendUnique(_attachmentPaths, paths));
  }

  Future<void> _confirmRemoveMedia() async {
    if (await _confirmRemoveProductMedia(context) && mounted) setState(() => _imagePath = null);
  }

  Future<void> _save() async {
    if (_isSaving) return;
    final res = _validateAndBuildProduct(
      initial: widget.initial, name: _name.text, details: _details.text,
      priceText: _price.text, stockText: _stock.text, skuText: _sku.text,
      categoryText: _category.text, variantsText: _variants.text,
      contactText: _contact.text, isAvailable: _isAvailable,
      isService: _isService, isBasePrice: _isBasePrice,
      imagePath: _imagePath, mediaPaths: _mediaPaths,
      attachmentPaths: _attachmentPaths,
    );
    if (res.product == null) {
      setState(() { _error = res.error; _errorField = res.errorField; });
      return;
    }
    setState(() { _error = null; _errorField = null; _isSaving = true; });
    final raw = res.product!;
    final persistedMain = await StoreMediaStorage.persistFile(raw.imagePath, raw.id);
    final persistedGallery = await StoreMediaStorage.persistAll(raw.mediaPaths, raw.id);
    final persistedDocs = await StoreMediaStorage.persistAll(raw.attachmentPaths, raw.id);
    if (!mounted) return;
    Navigator.of(context).pop(
      raw.copyWith(
        imagePath: persistedMain,
        mediaPaths: persistedGallery,
        attachmentPaths: persistedDocs,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final dividerColor = visual.isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.08);
    return Theme(
      data: AutomationVisual.theme(context),
      child: Scaffold(
        backgroundColor: visual.canvas,
        resizeToAvoidBottomInset: true,
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ProductDialogHeader(
                isEditing: widget.initial != null, isSaving: _isSaving,
                onClose: () => Navigator.of(context).pop(), onSave: _save,
              ),
              Divider(height: 1, color: dividerColor),
              Expanded(
                child: ProductDialogForm(
                  name: _name, details: _details, price: _price, stock: _stock,
                  sku: _sku, category: _category, variants: _variants, contact: _contact,
                  isAvailable: _isAvailable, isService: _isService, isBasePrice: _isBasePrice,
                  imagePath: _imagePath, mediaPaths: _mediaPaths,
                  attachmentPaths: _attachmentPaths, error: _error,
                  errorField: _errorField, isSaving: _isSaving,
                  onAvailabilityChanged: (v) => setState(() => _isAvailable = v),
                  onTypeChanged: (service) => setState(() {
                    _isService = service;
                    if (service && _category.text.trim().isEmpty) {
                      _category.text = 'Servicios';
                    }
                  }),
                  onBasePriceChanged: (v) => setState(() => _isBasePrice = v),
                  onPickMedia: _pickMedia, onRemoveMedia: _confirmRemoveMedia,
                  onAddExtraMedia: _pickExtraMedia,
                  onRemoveExtraMedia: (p) => setState(() => _mediaPaths.remove(p)),
                  onAddAttachments: _pickAttachments,
                  onRemoveAttachment: (p) => setState(() => _attachmentPaths.remove(p)),
                ),
              ),
              Divider(height: 1, color: dividerColor),
              ProductDialogFooter(
                isEditing: widget.initial != null, isSaving: _isSaving,
                onCancel: () => Navigator.of(context).pop(), onSave: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
