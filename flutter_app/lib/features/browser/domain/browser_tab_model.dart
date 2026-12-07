import 'browser_url_resolver.dart';

/// Modelo inmutable de una pestaña de Nano Browser con soporte de perfil aislado
/// y estado de salud del proceso renderer.
///
/// QUÉ HACE:
/// - Conserva URL, título, historial, zoom, errores y el `profileId` de AndroidX WebKit.
/// - Marca `isRendererUnresponsive` cuando `WebViewRenderProcessClient` detecta bloqueo.
class BrowserTabModel {
  final String id;
  final String url;
  final String title;
  final String? faviconUrl;
  final bool isLoading;
  final double progress;
  final bool canGoBack;
  final bool canGoForward;
  final bool isSecure;
  final double zoomLevel;
  final bool isGridView;
  final bool hasError;
  final String? errorMessage;
  final int? errorCode;
  final String profileId;
  final bool isRendererUnresponsive;

  const BrowserTabModel({
    required this.id,
    required this.url,
    this.title = 'Nueva Pestaña',
    this.faviconUrl,
    this.isLoading = false,
    this.progress = 0.0,
    this.canGoBack = false,
    this.canGoForward = false,
    this.isSecure = true,
    this.zoomLevel = 1.0,
    this.isGridView = false,
    this.hasError = false,
    this.errorMessage,
    this.errorCode,
    this.profileId = 'default',
    this.isRendererUnresponsive = false,
  });

  String get displayHost => BrowserUrlResolver.extractHost(url);

  /// Verdadero cuando la pestaña pertenece a un perfil privado efímero.
  bool get isPrivate => profileId.startsWith('private-');

  /// Verdadero cuando la pestaña está aislada para un agente de automatización.
  bool get isAgentProfile => profileId.startsWith('agent-');

  /// Verdadero cuando la pestaña utiliza un perfil distinto del principal (`default`).
  bool get hasIsolatedProfile => profileId != 'default';

  BrowserTabModel copyWith({
    String? id,
    String? url,
    String? title,
    String? faviconUrl,
    bool? isLoading,
    double? progress,
    bool? canGoBack,
    bool? canGoForward,
    bool? isSecure,
    double? zoomLevel,
    bool? isGridView,
    bool? hasError,
    String? errorMessage,
    int? errorCode,
    String? profileId,
    bool? isRendererUnresponsive,
    bool clearError = false,
  }) {
    return BrowserTabModel(
      id: id ?? this.id,
      url: url ?? this.url,
      title: title ?? this.title,
      faviconUrl: faviconUrl ?? this.faviconUrl,
      isLoading: isLoading ?? this.isLoading,
      progress: progress ?? this.progress,
      canGoBack: canGoBack ?? this.canGoBack,
      canGoForward: canGoForward ?? this.canGoForward,
      isSecure: isSecure ?? this.isSecure,
      zoomLevel: zoomLevel ?? this.zoomLevel,
      isGridView: isGridView ?? this.isGridView,
      hasError: clearError ? false : (hasError ?? this.hasError),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      errorCode: clearError ? null : (errorCode ?? this.errorCode),
      profileId: profileId ?? this.profileId,
      isRendererUnresponsive:
          isRendererUnresponsive ?? this.isRendererUnresponsive,
    );
  }

  /// Compara valor a valor los 15 campos para omitir emisiones redundantes.
  bool hasSameFields(BrowserTabModel other) =>
      id == other.id &&
      url == other.url &&
      title == other.title &&
      faviconUrl == other.faviconUrl &&
      isLoading == other.isLoading &&
      progress == other.progress &&
      canGoBack == other.canGoBack &&
      canGoForward == other.canGoForward &&
      isSecure == other.isSecure &&
      zoomLevel == other.zoomLevel &&
      isGridView == other.isGridView &&
      hasError == other.hasError &&
      errorMessage == other.errorMessage &&
      errorCode == other.errorCode &&
      profileId == other.profileId &&
      isRendererUnresponsive == other.isRendererUnresponsive;
}
