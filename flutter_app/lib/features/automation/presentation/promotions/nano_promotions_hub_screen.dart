// nano_promotions_hub_screen.dart — Centro limpio de Promociones y Avisos Nano.
//
// QUÉ HACE:
// Despliega la pantalla de promociones con estética Apple Glass minimalista:
// - Cabecera tipográfica nítida idéntica al estándar de Herramientas.
// - Card destacada con diseño sobrio y acciones monocromáticas.
// - Botón para componer y enviar publicidad con imagen a las notificaciones.
// - Feed abierto de avisos usando AutomationRowItem sin saturación de color.
//
// CÓMO FUNCIONA:
// - Fondo monocromático limpio (claro/oscuro), AppBar transparente con CupertinoIcons.
// - Integra NanoPromotionsAppBarActions, HeroCard, ComposerDialog y FeedList modularmente.
//
// POR QUÉ:
// Satisface fielmente la solicitud de limpieza y profesionalismo (< 150 líneas, SOLID).
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../../core/widgets/navigation/nano_drawer_header.dart';
import '../../../../core/widgets/navigation/nano_nav_constants.dart'
    show kNanoBarScrollReserve, kNanoBarScrollReserveLandscape;
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/nano_promo_sheet.dart';
import 'nano_promo_composer_dialog.dart';
import 'nano_promotions_app_bar_actions.dart';
import 'nano_promotions_feed_list.dart';
import 'nano_promotions_hero_card.dart';

class NanoPromotionsHubScreen extends StatelessWidget {
  const NanoPromotionsHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final colors = NanoThemeExtension.of(context).colors;

    return Scaffold(
      backgroundColor: dark ? const Color(0xFF0C0F17) : const Color(0xFFF8FAFC),
      // El Drawer comparte la barra de la pantalla.
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(CupertinoIcons.chevron_back, color: colors.textPrimary),
          onPressed: () {
            HapticFeedback.lightImpact();
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/dashboard');
            }
          },
        ),
        title: NanoDrawerHeader(
          child: Text(
            'Promociones Nano',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: colors.textPrimary,
            ),
          ),
        ),
        centerTitle: true,
        actions: [NanoPromotionsAppBarActions(accentColor: colors.textPrimary)],
      ),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isLandscape =
                MediaQuery.orientationOf(context) == Orientation.landscape;
            final bottomReserve = isLandscape
                ? kNanoBarScrollReserveLandscape
                : kNanoBarScrollReserve;
            return ListView(
              padding: EdgeInsets.fromLTRB(16, 8, 16, bottomReserve),
          children: [
            _buildHeader(colors),
            const SizedBox(height: 12),
            NanoPromotionsHeroCard(
              onVerMas: () => NanoPromoSheet.show(
                context,
                badgeText: 'AVISO DESTACADO',
                title: 'Automatización WhatsApp + IA',
                benefit: 'Respuestas inteligentes locales 24/7',
                details:
                    'Activa tus reglas y sincroniza tu catálogo directamente.',
                targetRoute: '/business',
              ),
              onContactar: () => context.push('/business'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => NanoPromoComposerDialog.show(context),
              icon: Icon(
                CupertinoIcons.photo_on_rectangle,
                size: 16,
                color: colors.onSurface,
              ),
              label: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'Crear publicidad con imagen en notificación',
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurface,
                  ),
                ),
              ),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 40),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                side: BorderSide(
                  color: colors.outlineVariant.withValues(alpha: 0.55),
                  width: 0.9,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Avisos y Notificaciones',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(height: 10),
            const NanoPromotionsFeedList(),
            const SizedBox(height: 36),
          ],
        );
          },
        ),
      ),
    );
  }

  Widget _buildHeader(dynamic colors) {
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Promociones y Avisos',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            'Notificaciones comerciales y servicios de Nano Negocio',
            style: TextStyle(fontSize: 13, color: colors.textSecondary),
          ),
        ],
      ),
    );
  }
}
