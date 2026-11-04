import 'package:url_launcher/url_launcher.dart';
import '../domain/account_exceptions.dart';
import '../domain/billing_product.dart';
import '../domain/subscription_plan.dart';
import '../domain/subscription_repository.dart';

/// Límite explícito: no existe cliente Play Billing ni verificador de compras aquí.
/// Conserva el contrato; nunca genera productos, pagos o derechos sintéticos.
class GooglePlayBillingAdapter implements SubscriptionRepository {
  GooglePlayBillingAdapter();

  @override
  Stream<SubscriptionPlan> get subscriptionPlanStream => const Stream.empty();

  /// Un catálogo vacío evita ofrecer precios escritos a mano como precios de Play.
  @override
  Future<List<BillingProduct>> getAvailableProducts() async => const [];

  /// Sin comprobante verificado no se puede activar una suscripción.
  @override
  Future<bool> purchaseSubscription(String productId) async =>
      throw const BillingUnavailableException();

  /// No confunde ausencia de integración con ausencia de compras del usuario.
  @override
  Future<SubscriptionPlan> restorePurchases() async =>
      throw const BillingUnavailableException();

  /// El adaptador no puede acreditar el plan de una cuenta mediante estado en memoria.
  @override
  Future<SubscriptionPlan> getCurrentSubscription(String uid) async =>
      throw const BillingUnavailableException();

  /// Google Play administra sus propias suscripciones; un fallo no se silencia.
  @override
  Future<void> manageSubscription() async {
    final opened = await launchUrl(
      Uri.parse('https://play.google.com/store/account/subscriptions'),
      mode: LaunchMode.externalApplication,
    );
    if (!opened) throw const BillingUnavailableException();
  }
}