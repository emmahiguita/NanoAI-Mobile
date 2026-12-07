// app_inspector_tool_handler.dart
//
// QUÉ HACE:
// Manejador integral de inspección real (aplicaciones instaladas, archivos binarios y URLs).
//
// CÓMO FUNCIONA:
// - Si se pasa una ruta de archivo local: invoca [BrowserFileSignatureSniffer] para obtener
//   SHA-256, tamaño, magic bytes, tipo MIME real, discrepancias y nivel de riesgo de seguridad.
// - Si se pasa una URL web: audita el esquema (TLS/HTTPS), dominio, host y parámetros.
// - Si se pasa un nombre de app: consulta [InstalledAppCatalog] para resolver paquete, estado y versión.
// - Si se invoca sin argumentos: extrae la situación estructural visible actual.
//
// POR QUÉ EXISTE:
// Elimina simulaciones y centraliza la inspección de sistema y archivos bajo SRP (< 199 líneas).
library;

import 'dart:io';
import '../../agent_tools/registry/tool_registry.dart' show IToolHandler;
import '../../perception/current_situation.dart';
import '../../system/installed_app_catalog.dart';
import 'package:nanoai/features/browser/infrastructure/browser_file_signature_sniffer.dart';
import '../tool_call.dart';

class AppInspectorToolHandler implements IToolHandler {
  final InstalledAppCatalog? _catalog;
  final CurrentSituationSource? _situationSource;

  AppInspectorToolHandler({
    InstalledAppCatalog? catalog,
    CurrentSituationSource? situationSource,
  }) : _catalog = catalog,
       _situationSource = situationSource;

  @override
  List<String> get supportedTools => const [
    'dev.inspect_app',
    'inspect_app',
    'inspeccionar',
  ];

  @override
  bool supports(String toolName) {
    final lower = toolName.toLowerCase();
    return supportedTools.any((t) => t.toLowerCase() == lower);
  }

  @override
  Future<String> execute(ToolCall call) async {
    final target = (call.packageNameArg ??
            call.textArg ??
            call.selectorArg ??
            call.args?['target'] ??
            '')
        .toString()
        .trim();
    return inspect(target);
  }

  /// Procesa comandos de usuario vía `@inspeccionar <objetivo>`.
  Future<String> handleCommand(String rawInput) async {
    final input = rawInput.trim();
    return inspect(input);
  }

  /// Ejecuta la inspección real sobre el archivo, URL, aplicación o pantalla activa.
  Future<String> inspect(String target) async {
    // 1. Si no se especificó objetivo, inspeccionar la superficie visible actual
    if (target.isEmpty) {
      final situationSource = _situationSource;
      if (situationSource == null) {
        return 'Uso: @inspeccionar <nombre_app | archivo | url>.\n'
            'Ejemplos:\n'
            '• @inspeccionar whatsapp\n'
            '• @inspeccionar C:\\ruta\\archivo.exe\n'
            '• @inspeccionar https://ejemplo.com';
      }
      final situation = await situationSource();
      if (situation == null) {
        return '[inspector] Plataforma: ${Platform.operatingSystem} ${Platform.operatingSystemVersion}\n'
            '• Host: ${Platform.localHostname}\n'
            '• No hay superficie de accesibilidad externa vinculada.';
      }
      return _formatSituationReport(situation);
    }

    // 2. Si es una ruta de archivo local en disco, ejecutar inspección binaria profunda
    final candidateFile = File(target);
    final isFilePath = target.contains(r'\') || target.contains('/') || await candidateFile.exists();
    if (isFilePath && await candidateFile.exists()) {
      return _inspectLocalFile(candidateFile);
    }

    // 3. Si es una URL web, auditar esquema y dominio
    final uri = Uri.tryParse(target);
    if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
      return _inspectWebUrl(uri);
    }

    // 4. Si se especificó una app o paquete, buscar en el catálogo del sistema
    final catalog = _catalog;
    if (catalog == null) {
      return '[inspector] Catálogo de aplicaciones no disponible en este perfil.';
    }

    final match = await catalog.findApp(target);
    return switch (match) {
      AppMatchResolved(:final app) =>
        '[inspector] Aplicación: ${app.label}${app.system ? " (Sistema)" : " (Usuario)"}\n'
            '• Identificador: ${app.packageName}\n'
            '• Versión: ${app.versionName ?? "N/A"}\n'
            '• Habilitada: ${app.enabled ? "Sí" : "No"}\n'
            '• Ejecutable: ${app.launchable ? "Sí" : "No"}',
      AppMatchAmbiguous(:final candidates) =>
        '[inspector] Múltiples aplicaciones coinciden:\n'
            '${candidates.take(4).map((c) => "• ${c.label} (${c.packageName})").join("\n")}',
      AppMatchNotFound() =>
        '[inspector] Objetivo "$target" no encontrado en el inventario ni en disco.',
    };
  }

  Future<String> _inspectLocalFile(File file) async {
    final report = await BrowserFileSignatureSniffer.inspectAsMap(
      file: file,
      declaredMime: '',
      sourceUrl: '',
    );
    final sizeBytes = report['sizeBytes'] as int? ?? 0;
    final sizeKb = (sizeBytes / 1024).toStringAsFixed(1);
    final warnings = (report['warnings'] as List?)?.join(', ') ?? 'ninguna';

    return '[inspector_archivo] Archivo: ${report['filename']}\n'
        '• Ruta: ${file.path}\n'
        '• Tamaño: $sizeBytes bytes ($sizeKb KB)\n'
        '• SHA-256: ${report['sha256']}\n'
        '• Tipo real (magic bytes): ${report['realMime']}\n'
        '• Paquete APK: ${report['isApk'] == true ? "Sí" : "No"}\n'
        '• Nivel de riesgo: ${report['riskLevel']}\n'
        '• Advertencias: $warnings';
  }

  String _inspectWebUrl(Uri uri) {
    final isSecure = uri.scheme == 'https';
    final port = uri.hasPort ? ':${uri.port}' : '';
    return '[inspector_url] Destino web: ${uri.toString()}\n'
        '• Protocolo: ${uri.scheme.toUpperCase()} (${isSecure ? "Cifrado TLS seguro" : "INSEGURO (texto plano)"})\n'
        '• Host: ${uri.host}$port\n'
        '• Ruta: ${uri.path.isEmpty ? "/" : uri.path}\n'
        '• Parámetros: ${uri.queryParameters.isEmpty ? "ninguno" : uri.queryParameters.keys.join(", ")}\n'
        '• Veredicto de seguridad: ${isSecure ? "Aceptable" : "ALTO RIESGO: Tráfico sin cifrar"}';
  }

  String _formatSituationReport(CurrentSituation situation) {
    final pkg = situation.packageName.isNotEmpty ? situation.packageName : 'Desconocido';
    final nodes = situation.structuralEvidence.objects.length;
    final surface = situation.surfaceKind.name;

    return '[inspector_pantalla]\n'
        '• Paquete activo: $pkg\n'
        '• Superficie: $surface\n'
        '• Elementos detectados: $nodes\n'
        '• Evidencia estructural: ${situation.hasStructuralEvidence ? "Confiable" : "Parcial"}';
  }
}
