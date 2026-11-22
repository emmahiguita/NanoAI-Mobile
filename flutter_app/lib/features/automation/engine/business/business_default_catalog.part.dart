// business_default_catalog.part.dart
//
// QUÉ HACE:
// Contiene la biografía profesional ("Quién Soy") de Emmanuel y las 8 fichas oficiales
// de productos, códigos fuente completos y servicios de ingeniería móvil en Flutter y Kotlin.
//
// CÓMO FUNCIONA:
// - Se integra como `part of 'business_default_preset.dart'`.
// - Define `defaultNanoStoreCatalog` con precios base iniciales en COP y variantes en 3 niveles
//   de complejidad (Nivel 1 Base, Nivel 2 Intermedio, Nivel 3 Avanzado) sujetos a cotización.
//
// POR QUÉ:
// Mantiene cada archivo por debajo de 199 líneas cumpliendo Clean Architecture y garantiza
// que Nano Tienda exponga la identidad de Emmanuel, sus códigos fuente y su modelo de cotización.

part of 'business_default_preset.dart';

/// Presentación profesional textual de Emmanuel ("Quién Soy") para PDF y agente IA.
const String emmanuelDeveloperBio =
    'Soy Emmanuel, ingeniero de software especializado en desarrollo móvil con '
    'Flutter (Android / iOS) y Kotlin nativo. Diseño y construyo aplicaciones completas '
    'con IA local y cloud, navegadores embebidos, automatización de mensajería y canales '
    'nativos avanzados. Entrego código fuente 100% completo, modular y auditable, con '
    'garantía técnica de 30 días. Los precios publicados son valores base iniciales '
    'sujetos a cotización según alcance e integraciones.';

/// Producto principal de Nano Tienda (Código Fuente Completo Flutter + Kotlin),
/// con valor fijo inicial base y niveles de cotización según complejidad del proyecto.
const defaultNanoStoreProduct = BusinessProduct(
  id: 'nano_suite_mobile_01',
  name: 'Código Fuente Completo · Nano AI Suite Mobile (Flutter + Kotlin)',
  details:
      'Precio base inicial desde \$6.500.000 COP (cotización final según personalización y alcance). '
      'Entrega del 100% del código fuente modular en Flutter y Kotlin nativo: motor de agentes IA (local/cloud), '
      'navegador WebView++ con escudo anti-tracking, automatización multicanal, Nano Tienda, generador PDF y canales nativos. '
      'Incluye repositorio Git completo, documentación técnica, 1 sesión de compilación en vivo y 30 días de garantía.',
  price: 6500000,
  stock: 10,
  sku: 'EMM-SRC-NANO-01',
  category: 'Código Fuente Completo',
  variants: [
    'Nivel 1 Base: Licencia Código Fuente Completo (\$6.500.000)',
    'Nivel 2 Intermedio: Código + Rebranding y Credenciales (Cotizar)',
    'Nivel 3 Avanzado: Suite + Módulos a Medida y Despliegue (Cotizar)',
  ],
  imagePath: 'assets/owl/welcome.webp',
  isAvailable: true,
);

/// Catálogo oficial predeterminado de código fuente completo y servicios mobile de Emmanuel (Flutter & Kotlin).
const List<BusinessProduct> defaultNanoStoreCatalog = [
  defaultNanoStoreProduct,
  BusinessProduct(
    id: 'webview_shield_src_05',
    name: 'Código Fuente · Navegador Mobile WebView++ & Escudo Anti-Tracking (Flutter + Kotlin)',
    details:
        'VALOR BASE INICIAL DESDE \$2.900.000 COP (Cotización final según integraciones y reglas de seguridad). '
        'Código fuente completo del motor WebView++ programado por Emmanuel en Flutter y Kotlin nativo (androidx.webkit): '
        'aislamiento real MULTI_PROFILE (principal, privado efímero y agente IA), escudo de privacidad en 3 niveles, '
        'protección anti-fingerprinting (Canvas/Audio/WebGL), almacenamiento 3P efímero, guardia HTTPS-First TLS real, '
        'inspector de riesgo APK/SHA-256, modo escritorio compatible con YouTube y guardia térmica de pestañas.',
    price: 2900000,
    stock: 10,
    sku: 'EMM-SRC-WEB-05',
    category: 'Código Fuente Completo',
    variants: [
      'Nivel 1 Base: Código Fuente Módulo WebView++ (\$2.900.000)',
      'Nivel 2 Intermedio: Integración en tu App Flutter actual (Cotizar)',
      'Nivel 3 Avanzado: Navegador Corporativo / Kiosco a Medida (Cotizar)',
    ],
    imagePath: 'assets/owl/welcome.webp',
    isAvailable: true,
  ),
  BusinessProduct(
    id: 'crm_whatsapp_pdf_src_06',
    name: 'Código Fuente · Motor CRM WhatsApp, Catálogo PDF y Agente Comercial IA',
    details:
        'VALOR BASE INICIAL DESDE \$3.200.000 COP (Cotización final según canales y reglas de negocio a integrar). '
        'Código fuente del módulo de Atención Comercial Automatizada, Nano Tienda integrada y Generador de Catálogos PDF '
        'en Flutter + Kotlin: perfil comercial (BusinessFacts, ToneProfile, FAQs, reglas y límite de aprobación humana), '
        'biblioteca de documentos con extractor de productos desde PDF y servicios nativos Android supervisados.',
    price: 3200000,
    stock: 10,
    sku: 'EMM-SRC-BOT-06',
    category: 'Código Fuente Completo',
    variants: [
      'Nivel 1 Base: Código Fuente Módulo Comercial + PDF (\$3.200.000)',
      'Nivel 2 Intermedio: Adaptación a tu Rubro + Prompts IA (Cotizar)',
      'Nivel 3 Avanzado: Conexión con API Cloud / CRM Externo (Cotizar)',
    ],
    imagePath: 'assets/owl/welcome.webp',
    isAvailable: true,
  ),
  BusinessProduct(
    id: 'custom_mobile_app_02',
    name: 'Desarrollo de App Móvil a Medida (Flutter & Kotlin)',
    details:
        'VALOR BASE INICIAL DESDE \$4.800.000 COP (Precio base para alcance MVP · El valor final se cotiza según la dificultad, '
        'pantallas e integraciones del proyecto). Desarrollo profesional desde cero para Android e iOS programado directamente '
        'por Emmanuel en Flutter y Kotlin nativo con entrega del 100% del código fuente. Alcance Base: MVP funcional de hasta '
        '6 pantallas, autenticación, API REST/Firebase, UI Material 3 / Liquid Glass, base de datos local y APK/AAB firmado.',
    price: 4800000,
    stock: 5,
    sku: 'EMM-DEV-APP-02',
    category: 'Desarrollo Mobile',
    variants: [
      'Nivel 1 Base: MVP Funcional hasta 6 pantallas (Desde \$4.800.000)',
      'Nivel 2 Intermedio: App con Pasarela de Pagos / Mapas / Chat (Cotizar)',
      'Nivel 3 Avanzado: Plataforma Enterprise + Panel Admin + IA (Cotizar)',
    ],
    imagePath: 'assets/owl/welcome.webp',
    isAvailable: true,
  ),
  BusinessProduct(
    id: 'ai_automation_module_03',
    name: 'Módulo de IA, Automatización y Servicios Nativos (Kotlin / Flutter)',
    details:
        'VALOR BASE INICIAL DESDE \$2.400.000 COP (Tarifa base por módulo estándar · Sujeto a cotización según complejidad técnica). '
        'Ingeniería e integración de módulos de Inteligencia Artificial (Gemini, OpenAI, Claude, DeepSeek o modelos locales On-Device '
        'MNN/LiteRT/GGUF con Function Calling / MCP), canales nativos Kotlin (MethodChannel/EventChannel), servicios en segundo plano '
        '(ForegroundService) y automatización Android con entrega del código fuente completo Dart + Kotlin.',
    price: 2400000,
    stock: 8,
    sku: 'EMM-AI-MOD-03',
    category: 'Ingeniería e IA',
    variants: [
      'Nivel 1 Base: Integración IA Cloud o MethodChannel Base (Desde \$2.400.000)',
      'Nivel 2 Intermedio: Agente con Tools MCP + Background Service (Cotizar)',
      'Nivel 3 Avanzado: Runtime IA Local On-Device / JNI / C++ Nativo (Cotizar)',
    ],
    imagePath: 'assets/owl/welcome.webp',
    isAvailable: true,
  ),
  BusinessProduct(
    id: 'backend_api_cloud_07',
    name: 'Desarrollo de Backend, API Segura, Base de Datos y Panel Web Admin',
    details:
        'VALOR BASE INICIAL DESDE \$2.800.000 COP (Cotización final según volumen de endpoints, integraciones y arquitectura cloud). '
        'Diseño y programación de la infraestructura Backend, API y Base de Datos para tu aplicación móvil con entrega del 100% del '
        'código fuente: autenticación segura (JWT/OAuth2/Firebase/Supabase), modelado PostgreSQL/Firestore, control de roles (RBAC), '
        'webhooks y scripts de despliegue en Cloud Run, VPS o Railway.',
    price: 2800000,
    stock: 6,
    sku: 'EMM-FULL-API-07',
    category: 'Backend y Cloud',
    variants: [
      'Nivel 1 Base: API REST + Auth + Base de Datos (Desde \$2.800.000)',
      'Nivel 2 Intermedio: Backend + Webhooks de Pago + Panel Admin (Cotizar)',
      'Nivel 3 Avanzado: Arquitectura Tiempo Real / Alta Escala (Cotizar)',
    ],
    imagePath: 'assets/owl/welcome.webp',
    isAvailable: true,
  ),
  BusinessProduct(
    id: 'mobile_audit_deploy_04',
    name: 'Auditoría de Arquitectura, Refactorización y Despliegue en Tiendas',
    details:
        'VALOR BASE INICIAL DESDE \$950.000 COP (Tarifa base para auditoría o publicación estándar · Refactorizaciones mayores se '
        'cotizan según el tamaño del repositorio). Diagnóstico profundo de código fuente Flutter y Kotlin, corrección de fugas de '
        'memoria o errores Gradle/Xcode, configuración de firmas de producción (Keystore/Certificados), generación de AAB/IPA '
        'release y publicación oficial en Google Play Console y App Store Connect (Codemagic / Fastlane).',
    price: 950000,
    stock: 10,
    sku: 'EMM-AUD-DEP-04',
    category: 'Consultoría y Despliegue',
    variants: [
      'Nivel 1 Base: Auditoría Técnica o Publicación en Tiendas (Desde \$950.000)',
      'Nivel 2 Intermedio: Corrección de Bugs Críticos + Optimización FPS/RAM (Cotizar)',
      'Nivel 3 Avanzado: Refactorización Completa a Clean Architecture (Cotizar)',
    ],
    imagePath: 'assets/owl/welcome.webp',
    isAvailable: true,
  ),
  BusinessProduct(
    id: 'engineering_sprint_08',
    name: 'Sprint de Ingeniería Dedicado / Desarrollo Personalizado con Emmanuel',
    details:
        'VALOR BASE INICIAL DESDE \$1.450.000 COP (Tarifa base por Sprint Técnico Focalizado · Alcances mayores se cotizan por objetivos). '
        'Contratación directa de Emmanuel por sprint de ingeniería para construir una funcionalidad específica en tu app actual, '
        'integrar un SDK nativo, resolver bloqueos complejos de arquitectura o acompañar técnicamente a tu equipo con entrega en Git '
        'bajo estándares Clean Code (<200 líneas/archivo) y compilación verificada con 0 errores.',
    price: 1450000,
    stock: 6,
    sku: 'EMM-SPR-DEV-08',
    category: 'Consultoría y Despliegue',
    variants: [
      'Nivel 1 Base: Sprint Focalizado 1 Funcionalidad / Módulo (Desde \$1.450.000)',
      'Nivel 2 Intermedio: Sprint Quincenal de Desarrollo e Integración (Cotizar)',
      'Nivel 3 Avanzado: Acompañamiento Mensual de Arquitectura Mobile (Cotizar)',
    ],
    imagePath: 'assets/owl/welcome.webp',
    isAvailable: true,
  ),
];
