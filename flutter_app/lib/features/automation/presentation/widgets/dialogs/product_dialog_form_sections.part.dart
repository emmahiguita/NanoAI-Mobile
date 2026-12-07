part of 'product_dialog_form.dart';

/// Secciones de tipo (Producto/Servicio), información comercial, precio e inventario y contacto.
List<Widget> buildProductInfoPriceContactSections({
  required AutomationVisualPalette visual,
  required TextEditingController name,
  required TextEditingController category,
  required TextEditingController details,
  required TextEditingController price,
  required TextEditingController stock,
  required TextEditingController sku,
  required TextEditingController variants,
  required TextEditingController contact,
  required bool isService,
  required bool isBasePrice,
  required ValueChanged<bool> onTypeChanged,
  required ValueChanged<bool> onBasePriceChanged,
  required bool enabled,
  required FocusNode? nameFocus,
  required FocusNode? priceFocus,
  required FocusNode? stockFocus,
  required String? nameError,
  required String? priceError,
  required String? stockError,
}) => [
  const ProductFormHeading(icon: Icons.category_outlined, title: 'Tipo de ficha'),
  Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: SegmentedButton<bool>(
      segments: const [
        ButtonSegment<bool>(
          value: false,
          icon: Icon(Icons.inventory_2_outlined, size: 17),
          label: Text('Producto físico'),
        ),
        ButtonSegment<bool>(
          value: true,
          icon: Icon(Icons.design_services_outlined, size: 17),
          label: Text('Servicio / Cotizable'),
        ),
      ],
      selected: {isService},
      onSelectionChanged: enabled ? (s) => onTypeChanged(s.first) : null,
    ),
  ),
  ProductFormHeading(
    icon: isService ? Icons.design_services_outlined : Icons.inventory_2_outlined,
    title: isService ? 'Información del servicio' : 'Información del producto',
  ),
  NanoFormSection(
    children: [
      ProductFormField(
        controller: name,
        label: 'Nombre comercial *',
        hint: isService ? 'Ej. Desarrollo de App Móvil' : 'Ej. Camiseta deportiva',
        enabled: enabled,
        focusNode: nameFocus,
        errorText: nameError,
      ),
      ProductCategorySelector(controller: category, enabled: enabled),
      ProductFormField(
        controller: details,
        label: 'Descripción comercial (admite Markdown)',
        hint: isService
            ? 'Describe entregables, tiempos o alcance del servicio'
            : 'Describe el producto, materiales o usa formato Markdown',
        enabled: enabled,
        maxLines: 3,
      ),
    ],
  ),
  const SizedBox(height: 20),
  ProductFormHeading(
    icon: Icons.sell_outlined,
    title: isService ? 'Tarifa y cupos' : 'Precio e inventario',
  ),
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
      SwitchListTile.adaptive(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        title: Text(
          'Precio base ("Desde")',
          style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: visual.text),
        ),
        subtitle: Text(
          'Útil para servicios o proyectos cuyo valor varía según alcance',
          style: TextStyle(fontSize: 12, color: visual.textMuted),
        ),
        value: isBasePrice,
        onChanged: enabled ? onBasePriceChanged : null,
      ),
      ProductFormField(
        controller: sku,
        label: isService ? 'Código de servicio (opcional)' : 'Código SKU / Referencia',
        hint: isService ? 'Ej. SRV-001' : 'Ej. PROD-001',
        enabled: enabled,
        capitalization: TextCapitalization.characters,
      ),
      ProductFormField(
        controller: variants,
        label: isService ? 'Planes o niveles de servicio' : 'Variantes u opciones',
        hint: isService
            ? 'Ej. Básico, Profesional, Empresarial (separados por coma)'
            : 'Ej. S, M, L (separadas por coma)',
        enabled: enabled,
        maxLines: 3,
        textInputAction: TextInputAction.done,
      ),
    ],
  ),
  const SizedBox(height: 20),
  const ProductFormHeading(icon: Icons.contact_phone_outlined, title: 'Contacto directo'),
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
