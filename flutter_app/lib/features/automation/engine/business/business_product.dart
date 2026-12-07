// business_product.dart
//
// QUÉ HACE:
// Modelo inmutable de Producto o Servicio Comercial para el catálogo de Nano Tienda y el agente.
// Representa tipo (producto físico vs servicio), precio (fijo o base "Desde"), stock/cupos,
// variantes, galería multimedia y documentos técnicos adjuntos.
//
// CÓMO FUNCIONA:
// - Serializa y deserializa a JSON manteniendo compatibilidad total con fichas previas.
// - Genera formato monetario legible (`priceLabel` / `displayPriceLabel`) y `promptLine()`.

library;

/// Producto o servicio del catálogo comercial.
final class BusinessProduct {
  final String id;
  final String name;
  final String details;
  final int price;
  final int? stock;
  final String? sku;
  final String? category;
  final bool isAvailable;
  final bool isService;
  final bool isBasePrice;
  final List<String> variants;
  final String? imagePath;
  final String? contact;
  final List<String> mediaPaths;
  final List<String> attachmentPaths;
  final bool isManualEdit;

  const BusinessProduct({
    required this.id,
    required this.name,
    required this.details,
    required this.price,
    this.stock,
    this.sku,
    this.category,
    this.isAvailable = true,
    this.isService = false,
    this.isBasePrice = false,
    this.variants = const [],
    this.imagePath,
    this.contact,
    this.mediaPaths = const [],
    this.attachmentPaths = const [],
    this.isManualEdit = false,
  });

  /// Etiqueta de precio formateada con separadores de miles ($XX.XXX).
  String get priceLabel => _formatThousands(price);

  /// Indica si la ficha usa precio base cotizable ("Desde $X").
  bool get isBaseQuotePrice =>
      isBasePrice ||
      (sku ?? '').toUpperCase().startsWith('EMM-') ||
      details.toUpperCase().contains('VALOR BASE INICIAL');

  /// Indica si debe tratarse como servicio (explícito o por categoría/cotización).
  bool get treatsAsService =>
      isService ||
      isBaseQuotePrice ||
      (category ?? '').toLowerCase().contains('servicio');

  /// Etiqueta comercial para vitrina que muestra "Desde $X" en servicios/códigos cotizables.
  String get displayPriceLabel =>
      isBaseQuotePrice ? 'Desde $priceLabel' : priceLabel;

  BusinessProduct copyWith({
    String? id,
    String? name,
    String? details,
    int? price,
    int? stock,
    String? sku,
    String? category,
    bool? isAvailable,
    bool? isService,
    bool? isBasePrice,
    List<String>? variants,
    String? imagePath,
    String? contact,
    List<String>? mediaPaths,
    List<String>? attachmentPaths,
    bool? isManualEdit,
  }) {
    return BusinessProduct(
      id: id ?? this.id,
      name: name ?? this.name,
      details: details ?? this.details,
      price: price ?? this.price,
      stock: stock ?? this.stock,
      sku: sku ?? this.sku,
      category: category ?? this.category,
      isAvailable: isAvailable ?? this.isAvailable,
      isService: isService ?? this.isService,
      isBasePrice: isBasePrice ?? this.isBasePrice,
      variants: variants ?? this.variants,
      imagePath: imagePath ?? this.imagePath,
      contact: contact ?? this.contact,
      mediaPaths: mediaPaths ?? this.mediaPaths,
      attachmentPaths: attachmentPaths ?? this.attachmentPaths,
      isManualEdit: isManualEdit ?? this.isManualEdit,
    );
  }

  factory BusinessProduct.fromJson(Map<String, dynamic> json) =>
      BusinessProduct(
        id: (json['id'] as String?) ?? '',
        name: (json['name'] as String?) ?? '',
        details: (json['details'] as String?) ?? '',
        price: (json['price'] as num?)?.toInt() ?? 0,
        stock: (json['stock'] as num?)?.toInt(),
        sku: json['sku'] as String?,
        category: json['category'] as String?,
        isAvailable: json['isAvailable'] != false,
        isService: json['isService'] == true,
        isBasePrice: json['isBasePrice'] == true,
        variants:
            (json['variants'] as List?)?.map((e) => e.toString()).toList() ??
            const [],
        imagePath: json['imagePath'] as String?,
        contact: json['contact'] as String?,
        mediaPaths:
            (json['mediaPaths'] as List?)?.map((e) => e.toString()).toList() ??
            const [],
        attachmentPaths:
            (json['attachmentPaths'] as List?)
                ?.map((e) => e.toString())
                .toList() ??
            const [],
        isManualEdit: json['isManualEdit'] == true,
      );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'details': details,
    'price': price,
    if (stock != null) 'stock': stock,
    if (sku != null && sku!.isNotEmpty) 'sku': sku,
    if (category != null && category!.isNotEmpty) 'category': category,
    'isAvailable': isAvailable,
    if (isService) 'isService': true,
    if (isBasePrice) 'isBasePrice': true,
    if (variants.isNotEmpty) 'variants': variants,
    if (imagePath != null && imagePath!.isNotEmpty) 'imagePath': imagePath,
    if (contact != null && contact!.isNotEmpty) 'contact': contact,
    if (mediaPaths.isNotEmpty) 'mediaPaths': mediaPaths,
    if (attachmentPaths.isNotEmpty) 'attachmentPaths': attachmentPaths,
    if (isManualEdit) 'isManualEdit': true,
  };

  /// Línea compacta formateada para la memoria y contexto del agente de ventas.
  String promptLine() {
    if (!isAvailable) {
      return '- $name: $displayPriceLabel (NO DISPONIBLE TEMPORALMENTE / PAUSADO)';
    }
    final buffer = StringBuffer('- ');
    if (treatsAsService) buffer.write('[Servicio] ');
    if (category != null && category!.trim().isNotEmpty) {
      buffer.write('[${category!.trim()}] ');
    }
    buffer.write(name);
    final variantParts = <String>[];
    if (details.trim().isNotEmpty) variantParts.add(details.trim());
    if (variants.isNotEmpty) {
      variantParts.add('${treatsAsService ? "planes/alcance" : "variantes"}: ${variants.join(", ")}');
    }
    if (sku != null && sku!.trim().isNotEmpty) variantParts.add('SKU: ${sku!.trim()}');
    if (variantParts.isNotEmpty) buffer.write(' (${variantParts.join(" · ")})');
    final stockLabel = stock == null
        ? (treatsAsService ? 'servicio disponible' : 'stock no confirmado')
        : (stock == 0
              ? (treatsAsService ? 'sin cupos' : 'agotado')
              : (treatsAsService ? '$stock cupos disponibles' : 'stock $stock disponible'));
    buffer.write(': $displayPriceLabel ($stockLabel)');
    return buffer.toString();
  }

  static String _formatThousands(int value) {
    final digits = value.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
      buffer.write(digits[i]);
    }
    return '\$$buffer';
  }
}

/// Determina si una ruta multimedia corresponde a un formato de video soportado.
bool isStoreVideoMedia(String? path) {
  final clean = Uri.tryParse(path ?? '')?.path.toLowerCase() ?? '';
  return const ['.mp4', '.mov', '.mkv', '.webm', '.m4v', '.3gp'].any(clean.endsWith);
}
