/// WA-BUSINESS-01 — providers de hechos del negocio. La carga entra en la
/// barrera global de hidratación (automationStoresHydratedProvider) y el
/// bloque se lee EN VIVO en cada borrador (editar catálogo aplica desde el
/// siguiente mensaje, sin reconstruir el writer).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'business_facts.dart';
import 'business_response_templates.dart';
import 'business_profile.dart';
import 'business_presets.dart';
import 'business_text_matcher.dart';

part 'business_product_merge.part.dart';
part 'business_product_edit.part.dart';
part 'business_facts_state.part.dart';

final businessFactsStoreProvider = Provider<BusinessFactsStore>((ref) {
  return const BusinessFactsStore();
});

/// Resultado de una edición manual que el formulario puede resolver sin cerrarse.
enum BusinessProductSaveResult {
  saved,
  duplicateName,
  invalid,
  missing,
  unavailable,
}

final class BusinessFactsNotifier extends _BusinessFactsState
    with _BusinessProductEditing {
  BusinessFactsNotifier(super.store);

  /// Cambiar de rubro conserva frases personalizadas por el propietario.
  Future<bool> loadPreset(BusinessFacts preset) => _persist(
    (current) => preset.copyWith(responseTemplates: current.responseTemplates),
  );

  /// Aplica únicamente el contrato operativo; conserva todos los datos reales.
  Future<bool> setProfile(BusinessProfile profile) =>
      _persist((current) => current.copyWith(profile: profile));

  /// Persiste frases personalizadas sin modificar catálogo ni hechos del negocio.
  Future<bool> setResponseTemplates(BusinessResponseTemplates templates) =>
      _persist((current) => current.copyWith(responseTemplates: templates));

  Future<bool> setBusinessName(String name) =>
      _persist((current) => current.copyWith(businessName: name.trim()));

  /// Sincroniza importaciones por ID o nombre conservando referencias del catálogo.
  Future<bool> importProducts(
    List<BusinessProduct> incoming, {
    bool replaceAll = false,
  }) {
    if (replaceAll) {
      return _persist(
        (current) => current.copyWith(products: _mergeProducts([], incoming)),
      );
    }
    return _persist(
      (current) => current.copyWith(
        products: _mergeProducts(current.products, incoming),
      ),
    );
  }

  /// Persiste el borrado incluso cuando deja vacío el catálogo.
  Future<bool> removeProduct(String id) {
    return _persist(
      (current) => current.copyWith(
        products: [
          for (final p in current.products)
            if (p.id != id) p,
        ],
      ),
    );
  }

  Future<bool> setHours(String hours) {
    return _persist((current) => current.copyWith(hours: hours.trim()));
  }

  Future<bool> setDelivery(String delivery) {
    return _persist((current) => current.copyWith(delivery: delivery.trim()));
  }

  Future<bool> setPayments(String payments) {
    return _persist((current) => current.copyWith(payments: payments.trim()));
  }

  /// Incorpora destinos confirmados sobre los medios vigentes de la misma cola.
  Future<bool> appendPayments(List<String> lines) => _persist((current) {
    final payment = current.payments.trim();
    final additions = lines.where((line) => !payment.contains(line));
    return current.copyWith(
      payments: [if (payment.isNotEmpty) payment, ...additions].join('\n'),
    );
  });

  /// Restaura la configuración y catálogo completos desde un respaldo validado.
  Future<bool> restoreFacts(BusinessFacts next) => _persist((_) => next);

  Future<bool> setLocation(String location) {
    return _persist((current) => current.copyWith(location: location.trim()));
  }

  /// Descuenta existencias numéricas en productos físicos vendidos sin bajar de 0.
  Future<bool> decrementStockForItems(Map<String, int> soldQuantities) {
    if (soldQuantities.isEmpty) return Future<bool>.value(true);
    return _persist((current) {
      var changed = false;
      final updated = [
        for (final p in current.products)
          if (!p.treatsAsService &&
              p.stock != null &&
              p.stock! > 0 &&
              (soldQuantities[p.id] ?? 0) > 0)
            () {
              changed = true;
              final next = (p.stock! - soldQuantities[p.id]!).clamp(0, p.stock!);
              return p.copyWith(stock: next);
            }()
          else
            p,
      ];
      return changed ? current.copyWith(products: updated) : current;
    });
  }
}

final businessFactsNotifierProvider =
    StateNotifierProvider<BusinessFactsNotifier, BusinessFacts>((ref) {
      final notifier = BusinessFactsNotifier(
        ref.watch(businessFactsStoreProvider),
      );
      // Carga asíncrona de arranque; la barrera global espera `ready`.
      notifier.ready;
      return notifier;
    });
