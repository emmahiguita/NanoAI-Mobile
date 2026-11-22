// business_document_samples.dart — Ejemplos iniciales profesionales para Biblioteca (< 170 líneas).
// QUÉ HACE: Crea o actualiza 4 documentos de ejemplo válidos (PDF, CSV, TXT) con el perfil
//   profesional de Emmanuel (Flutter & Kotlin), sus códigos fuente, valores base iniciales en COP
//   y matriz de cotización por dificultad del proyecto.
// CÓMO FUNCIONA: Verifica el marcador `.nano_samples_seeded_v2` (y `.nano_samples_seeded`) en la raíz
//   del negocio; si solo existen las muestras genéricas v1, las actualiza al portafolio real de Emmanuel.
// POR QUÉ: Garantiza que la pestaña Biblioteca de Nano Tienda muestre ejemplos coherentes con los
//   servicios de ingeniería de software de Emmanuel sin sobrescribir documentos propios del usuario.
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:pdf/widgets.dart' as pw;
import 'business_document_library.dart';
import 'business_document_paths.dart';
import 'business_folder_library.dart';

final class BusinessDocumentSamples {
  static const _markerName = '.nano_samples_seeded';
  static const _markerV2Name = '.nano_samples_seeded_v2';
  static const _markerV3Name = '.nano_samples_seeded_v3';
  static const _folders = BusinessFolderLibrary();
  static const _sampleFileNames = {
    'Libro_3D_Arquitectura_Nano_AI.md',
    'Catalogo_Servicios_Ejemplo.pdf',
    'Cotizacion_Ejemplo.pdf',
    'Tarifario_Servicios.csv',
    'Guia_Bienvenida_Clientes.txt',
  };

  /// Siembra o actualiza los documentos de ejemplo y el Libro 3D interactivo en la Biblioteca.
  static Future<void> seedIfEmpty(
    BusinessDocumentLibrary library,
    String business,
  ) async {
    final root = await _folders.root(business);
    final marker = File(await checkedBusinessChild(root, _markerName));
    final markerV2 = File(await checkedBusinessChild(root, _markerV2Name));
    final markerV3 = File(await checkedBusinessChild(root, _markerV3Name));
    if (await markerV3.exists()) return;

    await _seed3dBook(business);
    if (await markerV2.exists()) {
      await markerV3.writeAsString('seeded_v3', flush: true);
      return;
    }

    final existing = await library.list(
      business,
      BusinessDocumentLibrary.allCategory,
    );
    final onlyLegacySamples =
        existing.isNotEmpty &&
        existing.every((doc) => _sampleFileNames.contains(doc.name));
    if (existing.isNotEmpty && !onlyLegacySamples) {
      await marker.writeAsString('seeded', flush: true);
      await markerV2.writeAsString('seeded_v2', flush: true);
      await markerV3.writeAsString('seeded_v3', flush: true);
      return;
    }

    await _writePdf(
      business,
      'Catálogos',
      'Catalogo_Servicios_Ejemplo.pdf',
      'Perfil Profesional y Catálogo — $business',
      const [
        'PERFIL: Ingeniería de software móvil especializada en Flutter (Android/iOS) y Kotlin nativo.',
        'GARANTÍA TÉCNICA: Entrega del 100% del código fuente modular, auditable y con 30 días de garantía.',
        'MODELO DE PRECIOS: Valores base iniciales (Desde \$ COP) sujetos a cotización según alcance e integraciones.',
        '• EMM-SRC-NANO-01: Código Fuente Completo Nano AI Suite Mobile (Flutter + Kotlin) — Base desde \$6.500.000 COP',
        '• EMM-SRC-WEB-05: Código Fuente Navegador Mobile WebView++ & Escudo Anti-Tracking — Base desde \$2.900.000 COP',
        '• EMM-SRC-BOT-06: Código Fuente Motor CRM WhatsApp, Catálogo PDF y Agente IA — Base desde \$3.200.000 COP',
        '• EMM-DEV-APP-02: Desarrollo de App Móvil a Medida (Flutter & Kotlin) — Base MVP desde \$4.800.000 COP',
        '• EMM-AI-MOD-03: Módulo de IA, Automatización y Canales Nativos (Kotlin/Flutter) — Base desde \$2.400.000 COP',
        '• EMM-FULL-API-07: Desarrollo de Backend, API Segura, Base de Datos y Panel Admin — Base desde \$2.800.000 COP',
        '• EMM-AUD-DEP-04: Auditoría de Arquitectura, Refactorización y Despliegue en Tiendas — Base desde \$950.000 COP',
        '• EMM-SPR-DEV-08: Sprint de Ingeniería Dedicado / Desarrollo Personalizado — Base desde \$1.450.000 COP',
      ],
    );
    await _writePdf(
      business,
      'Cotizaciones',
      'Cotizacion_Ejemplo.pdf',
      'Matriz de Cotización por Dificultad — $business',
      const [
        'Modalidad: Valores Fijos Iniciales (Base Desde) + Cotización según Complejidad Técnica',
        '1. Nivel 1 Base (1.0x Valor Inicial): Licencia de código fuente tal cual o desarrollo MVP dentro del alcance estándar.',
        '2. Nivel 2 Intermedio (1.3x a 1.7x): Rebranding, módulos extra, APIs REST, pasarelas de pago (Wompi/Stripe) o Firebase.',
        '3. Nivel 3 Avanzado / Enterprise (2.0x+): Ingeniería nativa Kotlin/C++, motores IA local On-Device, servicios 24/7 y SLA.',
        'Esquema de pago: Código fuente base contra entrega; proyectos a medida 50% inicio / 50% entrega (o 40/30/30 Enterprise).',
        'Vigencia de cotización: 15 días calendario · Moneda: COP (Pesos Colombianos) o USD/USDT internacional.',
      ],
    );
    await _writeText(
      business,
      'Servicios',
      'Tarifario_Servicios.csv',
      'SKU,Servicio_o_Codigo_Fuente,Categoria,Valor_Base_Inicial_COP,Cotizacion_Por_Dificultad,Entregable_Principal\n'
      'EMM-SRC-NANO-01,Codigo Fuente Completo Nano AI Suite Mobile,Codigo Fuente Completo,\$6.500.000,Nivel 1 Base / Nivel 2 Rebranding / Nivel 3 Enterprise,Repositorio Git Flutter+Kotlin 100%\n'
      'EMM-SRC-WEB-05,Codigo Fuente Navegador Mobile WebView++ Anti-Tracking,Codigo Fuente Completo,\$2.900.000,Nivel 1 Base / Nivel 2 Integracion / Nivel 3 Kiosco,Modulo WebView++ Dart+Kotlin\n'
      'EMM-SRC-BOT-06,Codigo Fuente Motor CRM WhatsApp y Catalogo PDF,Codigo Fuente Completo,\$3.200.000,Nivel 1 Base / Nivel 2 Rubro IA / Nivel 3 CRM Cloud,Motor Comercial + PDF + Agente\n'
      'EMM-DEV-APP-02,Desarrollo de App Movil a Medida (Flutter & Kotlin),Desarrollo Mobile,\$4.800.000,Se cotiza segun pantallas e integraciones,App Android/iOS + Codigo Fuente 100%\n'
      'EMM-AI-MOD-03,Modulo de IA Automatizacion y Servicios Nativos,Ingenieria e IA,\$2.400.000,Se cotiza segun complejidad IA/Kotlin nativo,Modulo Dart+Kotlin + Pruebas\n'
      'EMM-FULL-API-07,Desarrollo de Backend API Segura y Panel Admin,Backend y Cloud,\$2.800.000,Se cotiza segun endpoints y arquitectura cloud,API + Base de Datos + Despliegue\n'
      'EMM-AUD-DEP-04,Auditoria de Arquitectura Refactorizacion y Tiendas,Consultoria y Despliegue,\$950.000,Se cotiza segun tamano del repositorio,Informe + AAB/IPA firmado en tiendas\n'
      'EMM-SPR-DEV-08,Sprint de Ingenieria Dedicado con Emmanuel,Consultoria y Despliegue,\$1.450.000,Por sprint semanal o objetivos tecnicos,Entrega en Git verificada 0 errores\n',
    );
    await _writeText(
      business,
      'Clientes',
      'Guia_Bienvenida_Clientes.txt',
      'Guía Oficial de Contratación y Cotización — $business\n\n'
      '1. Quién te atiende: Emmanuel · Ingeniero de Software Mobile y Creador de Aplicaciones en Flutter y Kotlin.\n'
      '2. Horario de atención: Lunes a Viernes de 8:00 a. m. a 12:00 p. m. y de 2:00 p. m. a 7:00 p. m. (Hora Colombia · GMT-5).\n'
      '3. Valores Base Iniciales: Todos los precios del catálogo son valores iniciales desde \$X COP; el precio final se cotiza según la dificultad del proyecto.\n'
      '4. Para cotizar tu proyecto indica: tipo de código o app, plataformas (Android/iOS), integraciones requeridas y plazo estimado.\n',
    );
    await marker.writeAsString('seeded', flush: true);
    await markerV2.writeAsString('seeded_v2', flush: true);
    await markerV3.writeAsString('seeded_v3', flush: true);
  }

  /// Siembra el ejemplo interactivo de Libro 3D en Markdown con capítulos, tabla y código.
  static Future<void> _seed3dBook(String business) => _writeText(
    business,
    'Catálogos',
    'Libro_3D_Arquitectura_Nano_AI.md',
    '# Libro 3D · Arquitectura Nano AI Mobile\n\n'
    '> **Autor:** Emmanuel · Ingeniería Flutter, Kotlin & C++ On-Device  \n'
    '> **Interacción 3D:** Toca el icono superior **360°** para volver al Libro 3D y girarlo con el dedo.\n\n'
    '---\n\n'
    '## Capítulo 1 · Motor On-Device (C++ JNI & MNN)\n'
    'Nano AI ejecuta inferencia local y visión en tiempo real directamente en el SoC ARM64 del dispositivo Android sin depender de servidores externos.\n\n'
    '| Capa | Tecnología | Responsabilidad |\n'
    '| :--- | :--- | :--- |\n'
    '| **UI Expressive** | Flutter + Liquid Glass | Escenario 3D, Biblioteca y Dock adaptable |\n'
    '| **Orquestación** | Kotlin Services + JNI | OCR ML Kit, WhatsApp CRM y puente nativo |\n'
    '| **Núcleo Nativo** | C++17 / CMake / MNN | Inferencia LLM local y terminal PRoot Linux |\n\n'
    '## Capítulo 2 · Física del Escenario Libro 3D\n'
    'El componente `BusinessLibrary3dStage` proyecta una matriz de perspectiva (`setEntry(3, 2, 0.001)`) con amortiguación exponencial independiente de los FPS:\n\n'
    '```dart\n'
    'final matrix = Matrix4.identity()\n'
    '  ..setEntry(3, 2, 0.001) // Perspectiva 3D real\n'
    '  ..rotateX(controller.pitch)\n'
    '  ..rotateY(controller.yaw);\n'
    '```\n\n'
    '## Capítulo 3 · Documentos y Reportes PDF\n'
    '- **Exportación Unicode:** Fuentes TrueType `Inter` y `JetBrainsMono` incrustadas.\n'
    '- **Análisis de Datos:** Detección automática de métricas en `.csv`, `.xlsx`, `.docx` y `.pdf`.\n',
  );

  static Future<void> _writePdf(
    String business,
    String category,
    String fileName,
    String title,
    List<String> lines,
  ) async {
    pw.ThemeData? theme;
    try {
      final font = pw.Font.ttf(await rootBundle.load('assets/fonts/Inter-Regular.ttf'));
      theme = pw.ThemeData.withFont(base: font, bold: font, italic: font, boldItalic: font);
    } catch (_) {}
    final doc = pw.Document(theme: theme);
    doc.addPage(
      pw.Page(
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              title,
              style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 12),
            for (final line in lines) ...[
              pw.Text(line, style: const pw.TextStyle(fontSize: 11)),
              pw.SizedBox(height: 6),
            ],
          ],
        ),
      ),
    );
    final bytes = Uint8List.fromList(await doc.save());
    final dir = await _folders.folder(business, category);
    await File(
      await checkedBusinessChild(dir, fileName),
    ).writeAsBytes(bytes, flush: true);
  }

  static Future<void> _writeText(String business, String category, String fileName, String content) async {
    final dir = await _folders.folder(business, category);
    await File(await checkedBusinessChild(dir, fileName)).writeAsString(content, encoding: utf8, flush: true);
  }
}
