part of 'product_form_fields.dart';

/// Mantiene los campos en el mismo árbol al rotar o ampliar el texto.
class ProductFormFieldPair extends StatelessWidget {
  const ProductFormFieldPair({
    super.key,
    required this.first,
    required this.second,
  });

  final Widget first, second;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
      final available = constraints.maxWidth;
      const gap = 12.0;
      final width = available >= 320 * scale
          ? (available - gap) / 2
          : available;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          SizedBox(width: width, child: first),
          SizedBox(width: width, child: second),
        ],
      );
    },
  );
}

/// Par adaptable para precio unitario y stock disponible con validación.
class ProductInventoryFields extends StatelessWidget {
  const ProductInventoryFields({
    super.key,
    required this.price,
    required this.stock,
    required this.enabled,
    this.priceFocus,
    this.stockFocus,
    this.priceError,
    this.stockError,
  });

  final TextEditingController price, stock;
  final bool enabled;
  final FocusNode? priceFocus, stockFocus;
  final String? priceError, stockError;

  @override
  Widget build(BuildContext context) => ProductFormFieldPair(
    first: ProductFormField(
      controller: price,
      label: 'Precio unitario *',
      hint: '0',
      prefix: r'$ ',
      integer: true,
      enabled: enabled,
      focusNode: priceFocus,
      errorText: priceError,
      capitalization: TextCapitalization.none,
    ),
    second: ProductFormField(
      controller: stock,
      label: 'Stock disponible',
      hint: 'Ej. 15',
      integer: true,
      enabled: enabled,
      focusNode: stockFocus,
      errorText: stockError,
      capitalization: TextCapitalization.none,
    ),
  );
}
