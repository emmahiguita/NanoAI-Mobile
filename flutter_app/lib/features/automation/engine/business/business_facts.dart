// business_facts.dart
//
// QUÉ HACE:
// Snapshot estructurado y almacenamiento persistente de los hechos del negocio
// (catálogo, horarios, envíos, métodos de pago y ubicación física) para el agente comercial.
//
// CÓMO FUNCIONA:
// - Carga y guarda atómicamente la sección `business` en `AutomationDbStoreClient` (SQLite).
// - Re-exporta `business_product.dart` y `business_facts_builder.dart` manteniendo retrocompatibilidad.
// - Distingue una instalación sin sección de una lectura fallida o corrupta.
//
// POR QUÉ:
// Aplica Clean Architecture y SOLID reduciendo el archivo a < 100 líneas con responsabilidades delimitadas.

library;

import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint;

import '../storage/automation_db_store_client.dart';
import 'business_default_preset.dart';
import 'business_facts_builder.dart';
import 'business_profile.dart';
import 'business_product.dart';
import 'business_response_templates.dart';

export 'business_default_preset.dart';
export 'business_facts_builder.dart';
export 'business_product.dart';

/// Snapshot completo de hechos comerciales del negocio.
final class BusinessFacts {
  final String businessName;
  final List<BusinessProduct> products;
  final String hours;
  final String delivery;
  final String payments;
  final String location;
  final BusinessProfile profile;
  // Las personalizaciones viven junto al negocio y migran con su JSON existente.
  final BusinessResponseTemplates responseTemplates;

  const BusinessFacts({
    this.businessName = '',
    this.products = const [],
    this.hours = '',
    this.delivery = '',
    this.payments = '',
    this.location = '',
    this.profile = const BusinessProfile(),
    this.responseTemplates = const BusinessResponseTemplates(),
  });

  bool get isEmpty =>
      businessName.trim().isEmpty &&
      products.isEmpty &&
      hours.trim().isEmpty &&
      delivery.trim().isEmpty &&
      payments.trim().isEmpty &&
      location.trim().isEmpty &&
      !profile.isConfigured &&
      responseTemplates.phrases.isEmpty;

  factory BusinessFacts.fromJson(Map<String, dynamic> json) => BusinessFacts(
    businessName: (json['businessName'] as String?) ?? '',
    products: [
      for (final p in (json['products'] as List?) ?? const [])
        if (p is Map) BusinessProduct.fromJson(p.cast<String, dynamic>()),
    ],
    hours: (json['hours'] as String?) ?? '',
    delivery: (json['delivery'] as String?) ?? '',
    payments: (json['payments'] as String?) ?? '',
    location: (json['location'] as String?) ?? '',
    profile: json['profile'] is Map
        ? BusinessProfile.fromJson(
            (json['profile'] as Map).cast<String, dynamic>(),
          )
        : const BusinessProfile(),
    responseTemplates: BusinessResponseTemplates.fromJson(
      json['responseTemplates'],
    ),
  );

  Map<String, Object?> toJson() => {
    'businessName': businessName,
    'products': [for (final p in products) p.toJson()],
    'hours': hours,
    'delivery': delivery,
    'payments': payments,
    'location': location,
    'profile': profile.toJson(),
    'responseTemplates': responseTemplates.toJson(),
  };

  /// Bloque autorizado para el prompt (todo el catálogo). Vacío → ''.
  String formatPromptBlock() => buildBusinessBlock(
    businessName: businessName,
    products: products,
    hours: hours,
    delivery: delivery,
    payments: payments,
    location: location,
    profile: profile,
  );

  /// Copia segura para que una edición no elimine otros hechos configurados.
  BusinessFacts copyWith({
    String? businessName,
    List<BusinessProduct>? products,
    String? hours,
    String? delivery,
    String? payments,
    String? location,
    BusinessProfile? profile,
    BusinessResponseTemplates? responseTemplates,
  }) => BusinessFacts(
    businessName: businessName ?? this.businessName,
    products: products ?? this.products,
    hours: hours ?? this.hours,
    delivery: delivery ?? this.delivery,
    payments: payments ?? this.payments,
    location: location ?? this.location,
    profile: profile ?? this.profile,
    responseTemplates: responseTemplates ?? this.responseTemplates,
  );
}

/// Almacenamiento persistente transaccional de hechos en SQLite (AutomationStoreDb).
class BusinessFactsStore {
  const BusinessFactsStore();

  static const section = 'business';

  /// Carga hechos comerciales y actualiza automáticamente el catálogo legado ($49.000)
  /// o el borrador `software_mobile.v1` al preset `software_mobile.v2` de Emmanuel,
  /// preservando cualquier producto personalizado o editado manualmente por el usuario.
  Future<BusinessFacts> load() async {
    try {
      final raw = await AutomationDbStoreClient.instance.section(
        section,
        strict: false,
      );
      if (raw == null) {
        return defaultBusinessFacts;
      }
      final map = (jsonDecode(raw) as Map).cast<String, dynamic>();
      final loaded = BusinessFacts.fromJson(map);
      final isLegacy49k =
          loaded.businessName.trim().isEmpty &&
          loaded.hours.trim().isEmpty &&
          loaded.products.length == 1 &&
          loaded.products.first.price == 49000;
      if (isLegacy49k) {
        await save(defaultBusinessFacts);
        return defaultBusinessFacts;
      }
      final isDraftV1 =
          loaded.profile.templateId == 'software_mobile.v1' ||
          (loaded.businessName.contains('Emmanuel') &&
              loaded.profile.rules.isEmpty);
      if (isDraftV1) {
        final mergedProducts = _mergeWithDefaults(loaded.products);
        final upgraded = defaultBusinessFacts.copyWith(
          products: mergedProducts,
          responseTemplates: loaded.responseTemplates,
        );
        await save(upgraded);
        return upgraded;
      }
      return loaded;
    } catch (error) {
      debugPrint('[BusinessFactsStore] error cargando facts: $error');
      return defaultBusinessFacts;
    }
  }

  /// Combina las 8 fichas predeterminadas de Emmanuel con productos propios o editados manualmente.
  List<BusinessProduct> _mergeWithDefaults(List<BusinessProduct> existing) {
    final byId = {for (final item in existing) item.id: item};
    final defaultIds = {for (final item in defaultNanoStoreCatalog) item.id};
    return [
      for (final preset in defaultNanoStoreCatalog)
        if (byId[preset.id]?.isManualEdit == true) byId[preset.id]! else preset,
      for (final custom in existing)
        if (!defaultIds.contains(custom.id)) custom,
    ];
  }

  Future<bool> save(BusinessFacts facts) => AutomationDbStoreClient.instance
      .putSection(section, jsonEncode(facts.toJson()));
}
