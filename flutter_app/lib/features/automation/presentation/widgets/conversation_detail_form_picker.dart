part of 'conversation_detail_sheet.dart';

/// Librería de Escritura Inteligente conectada en vivo a BusinessFacts.
/// Permite insertar con 1 toque respuestas ejecutivas, catálogo real con precios,
/// horarios en Colombia, medios de pago, entrega de código fuente y brief técnico.
extension ConversationDetailFormPicker on _ConversationDetailSheetState {
  void _showFormPicker() {
    final visual = AutomationVisual.of(context);
    final facts = ref.read(businessFactsNotifierProvider);
    final catalogLines = facts.products.isNotEmpty
        ? facts.products
              .take(5)
              .map((p) {
                final cat = (p.category ?? '').trim();
                return '• ${p.name}: ${p.priceLabel} COP (${cat.isEmpty ? "Servicio" : cat})';
              })
              .join('\n')
        : '• Consulta nuestro portafolio de desarrollo móvil en Flutter & Kotlin.';
    final items = <({IconData icon, String title, String desc, String text})>[
      (
        icon: Icons.waving_hand_rounded,
        title: 'Saludo y Presentación Ejecutiva',
        desc: 'Identidad comercial de ${facts.businessName}',
        text:
            '¡Hola! Te saluda Emmanuel de *${facts.businessName}*.\nSomos especialistas en desarrollo de aplicaciones móviles nativas y multiplataforma en *Flutter & Kotlin*, con entrega del *100% del código fuente* y propiedad intelectual.\n¿Qué proyecto o aplicación móvil deseas construir?',
      ),
      (
        icon: Icons.inventory_2_rounded,
        title: 'Catálogo de Código Fuente y Servicios',
        desc: 'Paquetes reales y precios en COP desde tu tienda',
        text:
            '*Portafolio Oficial — ${facts.businessName}:*\n$catalogLines\n\n¿Cuál de estas soluciones se ajusta mejor a tu proyecto?',
      ),
      (
        icon: Icons.schedule_rounded,
        title: 'Horario de Atención en Colombia',
        desc: 'Jornada hábil (sin sábados, domingos ni festivos)',
        text: '*Horario oficial de ingeniería y soporte:*\n${facts.hours}',
      ),
      (
        icon: Icons.account_balance_wallet_rounded,
        title: 'Medios de Pago y Facturación por Hitos',
        desc: 'Bancolombia, Nequi, Daviplata y esquema 50/30/20',
        text: '*Medios de Pago Oficiales:*\n${facts.payments}',
      ),
      (
        icon: Icons.verified_user_rounded,
        title: 'Entrega de Código Fuente 100% + Garantía',
        desc: 'Repositorio Git privado, compilación y cesión total',
        text:
            '*Modalidad de Entrega y Garantía:*\n${facts.delivery}\n\nIncluye sesión técnica de traspaso y garantía de estabilización post-entrega.',
      ),
      (
        icon: Icons.assignment_rounded,
        title: 'Brief de Cotización de App Mobile',
        desc: 'Formulario rápido para levantar alcance técnico',
        text:
            'Para prepararte una propuesta técnica y económica exacta hoy mismo, cuéntame:\n1. *Idea o giro de la app:*\n2. *Plataformas requeridas:* (Android / iOS / Panel Web)\n3. *¿Requiere código fuente completo o desarrollo desde cero?:*\n4. *Funciones clave o integraciones (Pagos, IA, WhatsApp, GPS):*',
      ),
    ];

    showNanoGlassWindow(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.auto_awesome_rounded, color: visual.accent, size: 19),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Librería de Escritura Inteligente',
                      style: TextStyle(
                        color: visual.text,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Respuestas conectadas a los datos reales de Nano Negocio.',
                style: TextStyle(color: visual.textMuted, fontSize: 11.5),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (_, index) {
                    final item = items[index];
                    return ListTile(
                      dense: true,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      tileColor: visual.surface.withValues(alpha: 0.72),
                      leading: CircleAvatar(
                        radius: 17,
                        backgroundColor: visual.accentSoft,
                        child: Icon(item.icon, color: visual.accent, size: 18),
                      ),
                      title: Text(
                        item.title,
                        style: TextStyle(
                          color: visual.text,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        item.desc,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: visual.textMuted, fontSize: 11.5),
                      ),
                      onTap: () {
                        Navigator.of(ctx).pop();
                        _safeSetState(() {
                          _inputController.text = item.text;
                          _inputController.selection =
                              TextSelection.fromPosition(
                                TextPosition(offset: item.text.length),
                              );
                          _statusText = 'Plantilla insertada: ${item.title}';
                        });
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
