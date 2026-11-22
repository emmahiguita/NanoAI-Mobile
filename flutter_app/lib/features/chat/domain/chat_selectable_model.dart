import 'package:nanoai/core/services/api_provider_service.dart';

/// Origen real del modelo o motor en el selector del Chat.
enum ChatModelOrigin {
  /// Modelo instalado físicamente en el almacenamiento del dispositivo (LiteRT, GGUF, MNN).
  device('INSTALADOS EN EL DISPOSITIVO'),

  /// Proveedor remoto conectado mediante API REST (OpenAI, Anthropic, Gemini, DeepSeek, Groq, etc.).
  api('PROVEEDORES API'),

  /// Agente o motor accesible desde el subsistema CLI / Terminal de Nano.
  cli('AGENTES Y CLI'),

  /// Modelo del catálogo oficial pendiente de descarga en el dispositivo.
  catalog('CATÁLOGO DISPONIBLE');

  const ChatModelOrigin(this.sectionTitle);
  final String sectionTitle;
}

/// Representa una opción verificable de modelo o agente en el selector del Chat.
///
/// Sustituye etiquetas estáticas o ambiguas ("Medium", "New", "Notice") por el
/// origen real (`ChatModelOrigin`), el motor/proveedor y el estado comprobado
/// en disco o en el almacén seguro de credenciales.
class ChatSelectableModel {
  const ChatSelectableModel({
    required this.id,
    required this.displayName,
    required this.subtitle,
    required this.provider,
    required this.origin,
    required this.statusLabel,
    this.isLocal = false,
    this.isInstalled = false,
    this.hasApiKey = false,
    this.isCli = false,
    this.localPath,
    this.routeTarget,
  });

  /// Identificador técnico del modelo o archivo.
  final String id;

  /// Nombre real y legible del modelo o proveedor.
  final String displayName;

  /// Subtítulo con motor o proveedor verificable (ej. "Motor local LiteRT · 2B", "Google Gemini API").
  final String subtitle;

  /// Proveedor asociado para enrutamiento de turnos.
  final ApiProviderKind provider;

  /// Categoría de origen para agrupar el selector.
  final ChatModelOrigin origin;

  /// Estado verificable ("Listo", "Instalado", "Sin clave", "Descargar", "Terminal").
  final String statusLabel;

  /// True si ejecuta inferencia local en el teléfono.
  final bool isLocal;

  /// True si el artefacto local fue verificado en el sistema de archivos.
  final bool isInstalled;

  /// True si el proveedor API cuenta con al menos una credencial configurada.
  final bool hasApiKey;

  /// True si representa un agente CLI del entorno Terminal.
  final bool isCli;

  /// Ruta absoluta al modelo instalado en el dispositivo.
  final String? localPath;

  /// Ruta de navegación opcional cuando el ítem abre una herramienta (ej. `/models` o `/terminal`).
  final String? routeTarget;

  /// Compatibilidad con consumidores que consultan etiqueta corta.
  String get tierTag => statusLabel;

  /// True cuando el modelo puede seleccionarse para responder de inmediato.
  bool get isReady =>
      (isLocal && isInstalled) || (!isLocal && !isCli && hasApiKey);
}
