// business_default_preset.dart
//
// QUÉ HACE:
// Define el preset comercial predeterminado de Emmanuel (Ingeniería de Software Mobile,
// Creador de Aplicaciones en Flutter y Kotlin, Venta de Código Fuente Completo y Servicios).
//
// CÓMO FUNCIONA:
// - Integra `business_default_catalog.part.dart` con `emmanuelDeveloperBio` y `defaultNanoStoreCatalog` (8 fichas).
// - Configura horarios laborales de Colombia (Lunes a Viernes, sin sábados, domingos ni festivos).
// - Incluye 6 FAQs, 4 reglas de cotización (`BusinessRule`) y flujo de levantamiento (`BusinessDialogue`).
//
// POR QUÉ:
// Establece que todos los valores de la tienda son precios base iniciales sujetos a cotización
// según la dificultad técnica del proyecto, exponiendo el perfil profesional de Emmanuel.

library;

import 'business_dialogue.dart';
import 'business_facts.dart';
import 'business_faq.dart';
import 'business_profile.dart';
import 'business_rule.dart';

part 'business_default_catalog.part.dart';

/// Configuración comercial completa predeterminada de Emmanuel en Nano Negocio y Nano Tienda.
const BusinessFacts defaultBusinessFacts = BusinessFacts(
  businessName:
      'Emmanuel · Ingeniería de Software Mobile, IA & Código Fuente (Flutter / Kotlin)',
  products: defaultNanoStoreCatalog,
  hours:
      'Lunes a Viernes de 8:00 a. m. a 12:00 p. m. y de 2:00 p. m. a 7:00 p. m. (Hora Colombia · GMT-5). Sábados, domingos y festivos cerrado.',
  delivery:
      'Entrega digital segura de código fuente 100% completo (repositorio Git privado en Flutter y Kotlin nativo, documentación de arquitectura y APK/AAB firmado), más 1 sesión en vivo de compilación y 30 días de garantía técnica.',
  payments:
      'Precios publicados como Valor Fijo Inicial (Base Desde) en COP sujetos a cotización final según complejidad del proyecto. Pagos en Colombia (Bancolombia, Nequi, Daviplata, PSE) o internacional (USD / USDT). Código fuente base: contra entrega; desarrollo a medida: 50% inicio y 50% entrega (o 40/30/30 en proyectos Enterprise).',
  location: 'Colombia (Atención Nacional e Internacional)',
  profile: defaultSoftwareBusinessProfile,
);

/// Perfil comercial predeterminado de ingeniería de software y código fuente de Emmanuel.
const BusinessProfile defaultSoftwareBusinessProfile = BusinessProfile(
  templateId: 'software_mobile.v2',
  sector: 'SOFTWARE_DEVELOPMENT',
  locale: 'es-CO',
  timezone: 'America/Bogota',
  currency: 'COP',
  intents: [
    'DEVELOPER_BIO',
    'SOURCE_CODE_LICENSE',
    'CUSTOM_APP_QUOTE',
    'AI_NATIVE_MODULE_QUOTE',
    'ARCHITECTURE_AUDIT_DEPLOY',
    'PRICING_COMPLEXITY_MODEL',
  ],
  tools: [
    'catalog.search',
    'catalog.quote_complexity',
    'proposal.generate_pdf',
    'handoff.emmanuel',
  ],
  handoffMessage:
      'Con gusto. He registrado los detalles técnicos de tu proyecto para que Emmanuel (Ingeniero Mobile Flutter & Kotlin) prepare tu cotización personalizada en horario hábil de lunes a viernes.',
  approvalAmount: 2000000,
  dialogues: [
    BusinessDialogue(
      id: 'quote_project_complexity',
      intent: 'CUSTOM_APP_QUOTE',
      requiredSlots: ['serviceType', 'platforms', 'modulesAndComplexity', 'timeline'],
      steps: [
        'present_base_price_and_tier_model',
        'collect_service_or_source_code_interest',
        'collect_target_platforms_and_integrations',
        'evaluate_complexity_tier',
        'confirm_custom_quote_or_handoff',
      ],
    ),
  ],
  rules: [
    BusinessRule(
      id: 'rule_base_price_disclosure',
      condition: 'alwaysOnPriceOrCatalogQuery',
      action:
          'Aclara siempre que el precio publicado es el Valor Fijo Inicial (Precio Base Desde) para el alcance estándar y que el valor final se cotiza según la dificultad técnica, módulos e integraciones del proyecto.',
      priority: 'HIGH',
    ),
    BusinessRule(
      id: 'rule_source_code_guarantee',
      condition: 'sourceCodeOrDevelopmentQuery',
      action:
          'Confirma que Emmanuel entrega el 100% del código fuente en Flutter y Kotlin nativo, modular, sin bloqueos de proveedor y con 30 días de garantía técnica.',
      priority: 'HIGH',
    ),
    BusinessRule(
      id: 'rule_quote_discovery',
      condition: 'customProjectOrTier2Tier3Request',
      action:
          'Solicita plataforma objetivo (Android/iOS), módulos o integraciones requeridas y plazo estimado para clasificar el proyecto en Nivel 1 Base, Nivel 2 Intermedio o Nivel 3 Avanzado.',
      priority: 'NORMAL',
    ),
    BusinessRule(
      id: 'rule_colombia_hours',
      condition: 'scheduleOrLiveSessionQuery',
      action:
          'Informa atención de Lunes a Viernes (8:00 a. m.–12:00 p. m. y 2:00 p. m.–7:00 p. m. GMT-5 Colombia; sábados, domingos y festivos cerrado).',
      priority: 'NORMAL',
    ),
  ],
  faq: [
    BusinessFaq(
      id: 'faq_quien_es_emmanuel',
      questionPatterns: [
        'quien eres',
        'quien es emmanuel',
        'experiencia como programador',
        'que tecnologias usan',
        'flutter y kotlin',
        'perfil profesional',
        'quien desarrolla',
      ],
      answer: emmanuelDeveloperBio,
    ),
    BusinessFaq(
      id: 'faq_precios_base_cotizacion',
      questionPatterns: [
        'los precios son fijos',
        'es el precio final',
        'como funciona la cotizacion',
        'valores fijos iniciales',
        'depende de la dificultad',
        'cuanto cuesta un proyecto',
        'precios del catalogo',
      ],
      answer:
          'Todos los precios publicados en Nano Tienda son Valores Fijos Iniciales (Precio Base Desde) que cubren el alcance estándar o la licencia base del código fuente. El valor final no es plano: se cotiza según la dificultad técnica del proyecto (Nivel 1 Base, Nivel 2 Intermedio o Nivel 3 Avanzado), módulos adicionales e integraciones.',
    ),
    BusinessFaq(
      id: 'faq_como_cotizar_proyecto',
      questionPatterns: [
        'como cotizar',
        'que necesitas para cotizar',
        'quiero una cotizacion',
        'desarrollo a medida',
        'personalizar codigo',
      ],
      answer:
          'Para cotizar tu proyecto según su dificultad técnica, indícame: 1) ¿Deseas licenciar un código fuente existente o desarrollar una app/módulo a medida?, 2) ¿Para Android, iOS o ambos?, 3) ¿Qué integraciones o funciones especiales requieres (pagos, IA, mapas, panel web, canales nativos)?, y 4) ¿Cuál es tu plazo estimado?',
    ),
    BusinessFaq(
      id: 'faq_codigo_completo',
      questionPatterns: [
        'entregan el codigo fuente',
        'venden el codigo completo',
        'incluye codigo fuente',
        'propiedad del codigo',
        'repositorio git',
      ],
      answer:
          'Sí. Todas las licencias y desarrollos a medida incluyen la entrega del 100% del código fuente en Flutter (Dart) y Kotlin nativo con arquitectura modular y limpia, sin bloqueos ni costos ocultos, listo para compilar, auditar y publicar.',
    ),
    BusinessFaq(
      id: 'faq_horarios_colombia',
      questionPatterns: [
        'trabajan sabados',
        'trabajan domingos',
        'atienden festivos',
        'fines de semana',
        'que dias trabajan',
        'horario de atencion',
      ],
      answer:
          'Mi horario de atención e ingeniería es de Lunes a Viernes de 8:00 a. m. a 12:00 p. m. y de 2:00 p. m. a 7:00 p. m. (Hora oficial de Colombia · GMT-5). Sábados, domingos y festivos colombianos permanece cerrado, pero puedes dejar los detalles de tu proyecto para cotizarlo en el siguiente bloque hábil.',
    ),
    BusinessFaq(
      id: 'faq_garantia_soporte',
      questionPatterns: [
        'tiene garantia',
        'incluye soporte',
        'ayudan a compilar',
        'capacitacion tecnica',
      ],
      answer:
          'Sí. Toda entrega de código fuente o desarrollo a medida incluye 1 sesión en vivo para verificar la compilación en tu entorno, documentación de arquitectura y 30 días de garantía técnica directa con Emmanuel sobre el alcance contratado.',
    ),
  ],
);
