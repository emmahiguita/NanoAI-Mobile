import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../application/account_providers.dart';
import '../widgets/nano_account_section.dart';
import '../widgets/nano_account_tile.dart';

/// Información comercial honesta: el perfil local no prueba una compra ni derechos Pro.
class SubscriptionPlansScreen extends ConsumerStatefulWidget {
  const SubscriptionPlansScreen({super.key});
  @override
  ConsumerState<SubscriptionPlansScreen> createState() => _SubscriptionPlansScreenState();
}

class _SubscriptionPlansScreenState extends ConsumerState<SubscriptionPlansScreen> {
  bool _opening = false;
  String? _error;

  /// Mantiene el enlace oficial existente y hace visible cualquier fallo de apertura.
  Future<void> _manage() async {
    if (_opening) return;
    setState(() { _opening = true; _error = null; });
    try {
      await ref.read(subscriptionRepositoryProvider).manageSubscription();
    } catch (_) {
      if (mounted) setState(() => _error = 'No se pudo abrir Google Play.');
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  /// Una superficie resume el dato registrado sin inventar precios, fechas ni beneficios.
  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(sessionGateProvider.select((s) => s.profile));
    final tier = profile.planTier.trim().toLowerCase();
    final label = switch (tier) {
      'free' => 'Gratuito', 'pro' => 'Pro', 'business' => 'Business',
      _ => 'Sin información',
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Mi plan'),
        leading: BackButton(onPressed: () =>
          context.canPop() ? context.pop() : context.go('/account'))),
      body: SafeArea(child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 128),
        children: [
          NanoAccountSection(title: 'Información de la cuenta', children: [
            NanoAccountTile(icon: CupertinoIcons.creditcard,
              title: 'Plan registrado: $label',
              subtitle: 'Dato del perfil local. No acredita una suscripción de pago.'),
            const NanoAccountTile(icon: CupertinoIcons.info_circle,
              title: 'Facturación no disponible en esta versión',
              subtitle: 'No hay una integración de compras y validación de derechos '
                'operativa en este módulo. No se ofrecen precios ni compras.'),
          ]),
          NanoAccountSection(title: 'Administración externa', children: [
            NanoAccountTile(icon: CupertinoIcons.arrow_up_right_square,
              title: 'Abrir suscripciones de Google Play',
              subtitle: 'Consulta las suscripciones de tu cuenta de Google Play.',
              onTap: _manage, isLoading: _opening),
          ]),
          if (_error != null) Padding(padding: const EdgeInsets.all(14),
            child: Semantics(liveRegion: true, child: Text(_error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error)))),
        ],
      )),
    );
  }
}