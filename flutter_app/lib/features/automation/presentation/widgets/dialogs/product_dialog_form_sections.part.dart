part of 'product_dialog_form.dart';

/// Secciones de información comercial, precio e inventario y contacto directo.
List<Widget> buildProductInfoPriceContactSections({
  required TextEditingController name,
  required TextEditingController category,
  required TextEditingController details,
  required TextEditingController price,
  required TextEditingController stock,
  required TextEditingController sku,
  required TextEditingController variants,
  required TextEditingController contact,
  required bool enabled,
  required FocusNode? nameFocus,
  required FocusNode? priceFocus,
  required FocusNode? stockFocus,
  required String? nameError,
  required String? priceError,
  required String? stockError,
}) => [
  const ProductFormHeading(
    icon: Icons.inventory_2_outlined,
    title: 'Información del producto',
  ),
  NanoFormSection(
    children: [
      ProductFormField(
        controller: name,
        label: 'Nombre comercial *',
        hint: 'Ej. Camiseta deportiva',
        enabled: enabled,
        focusNode: nameFocus,
        errorText: nameError,
      ),
      ProductCategorySelector(controller: category, enabled: enabled),
      ProductFormField(
        controller: details,
        label: 'Descripción comercial (admite Markdown)',
        hint: 'Describe el producto, alcance o usa formato Markdown',
        enabled: enabled,
        maxLines: 3,
      ),
    ],
  ),
  const SizedBox(height: 20),
  const ProductFormHeading(icon: Icons.sell_outlined, title: 'Precio e inventario'),
  NanoFormSection(
    children: [
      ProductInventoryFields(
        price: price,
        stock: stock,
        enabled: enabled,
        priceFocus: priceFocus,
        stockFocus: stockFocus,
        priceError: priceError,
        stockError: stockError,
      ),
      ProductFormField(
        controller: sku,
        label: 'Código SKU / Referencia',
        hint: 'Ej. PROD-001',
        enabled: enabled,
        capitalization: TextCapitalization.characters,
      ),
      ProductFormField(
        controller: variants,
        label: 'Variantes u opciones',
        hint: 'Ej. S, M, L (separadas por coma)',
        enabled: enabled,
        maxLines: 3,
        textInputAction: TextInputAction.done,
      ),
    ],
  ),
  const SizedBox(height: 20),
  const ProductFormHeading(
    icon: Icons.contact_phone_outlined,
    title: 'Contacto directo',
  ),
  NanoFormSection(
    children: [
      ProductFormField(
        controller: contact,
        label: 'WhatsApp, correo o enlace',
        hint: 'Ej. +57 300 000 0000, correo@dominio.com o https://...',
        enabled: enabled,
      ),
    ],
  ),
];
