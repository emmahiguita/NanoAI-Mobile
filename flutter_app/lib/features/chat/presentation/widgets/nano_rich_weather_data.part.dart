part of 'nano_rich_weather_card.dart';

/// Modelo de datos meteorológicos verificados para la tarjeta de clima del chat.
class NanoWeatherData {
  const NanoWeatherData({
    required this.temperature,
    required this.condition,
    required this.humidity,
    this.location,
    this.observedAt,
    this.consultedAt,
    this.mapTarget,
    this.isModeled = false,
  });

  final String temperature;
  final String condition;
  final String humidity;
  final String? location;
  final String? observedAt;
  final DateTime? consultedAt;
  final NanoMapTarget? mapTarget;
  final bool isModeled;

  factory NanoWeatherData.fromAmbient(AmbientContext context) {
    final temperature = RegExp(
      r'-?\d{1,2}(?:[\.,]\d+)?\s*°\s*[cC]',
    ).firstMatch(context.weather)?.group(0)?.replaceAll(' ', '');
    final humidity = RegExp(
      r'\d{1,3}\s*%',
    ).firstMatch(context.weather)?.group(0)?.replaceAll(' ', '');
    final condition = context.weather.split(';').first.trim();
    return NanoWeatherData(
      temperature: temperature ?? '—',
      condition: condition,
      humidity: humidity == null ? 'Humedad —' : 'Humedad $humidity',
      location: context.providerArea.isEmpty
          ? context.location
          : context.providerArea,
      observedAt: context.observationTime,
      consultedAt: context.lastUpdated,
    );
  }
}

/// Extrae la tarjeta del mensaje respetando siempre el sector/hora del turno en cualquier plataforma.
NanoWeatherData? _parseWeatherCard(String text) {
  final lower = text.toLowerCase();
  final isWeather =
      lower.contains('clima') ||
      lower.contains('temperatura') ||
      lower.contains('lluvia') ||
      lower.contains('humedad');
  if (!isWeather) return null;

  final temperature = RegExp(
    r'-?\d{1,2}(?:[\.,]\d+)?\s*°\s*[cC]',
  ).firstMatch(text)?.group(0)?.replaceAll(' ', '');
  final humidity =
      RegExp(r'humedad\s+(\d{1,3}\s*%)', caseSensitive: false)
          .firstMatch(text)
          ?.group(1)
          ?.replaceAll(' ', '') ??
      RegExp(r'\d{1,3}\s*%').firstMatch(text)?.group(0)?.replaceAll(' ', '');
  if (temperature == null || humidity == null) return null;

  final condition = lower.contains('tormenta')
      ? 'Tormenta'
      : lower.contains('llovizna')
      ? 'Llovizna'
      : lower.contains('chubasco')
      ? 'Chubascos'
      : lower.contains('lluvia')
      ? 'Lluvia'
      : lower.contains('niebla')
      ? 'Niebla'
      : lower.contains('despejado')
      ? 'Despejado'
      : lower.contains('nublado')
      ? 'Nublado'
      : 'Condiciones actuales';
  final sectorLabel = RegExp(
    r'^\s*Sector consultado:\s*([^\n.]+)',
    multiLine: true,
    caseSensitive: false,
  ).firstMatch(text)?.group(1)?.trim();
  final areaLabel = RegExp(
    r'^\s*Clima(?: actual)? en\s+([^:\n]+):',
    multiLine: true,
    caseSensitive: false,
  ).firstMatch(text)?.group(1)?.replaceAll('**', '').trim();
  final measuredCondition = RegExp(
    r'^\s*Clima(?: actual)?(?: en [^:\n]+)?:\s*([^;\n]+);',
    multiLine: true,
    caseSensitive: false,
  ).firstMatch(text)?.group(1)?.trim();
  final point = NanoMapQueryParser.parse(text);
  final time = RegExp(
    r'^\s*(Modelo Open-Meteo|Observación):\s*([^\n.]+)',
    multiLine: true,
    caseSensitive: false,
  ).firstMatch(text);
  final live = AmbientContextService.instance.latestForUi;
  final fallbackLocation = live != null && !live.isEmpty
      ? (live.providerArea.isNotEmpty ? live.providerArea : live.location)
      : null;
  final resolvedLocation = sectorLabel ?? areaLabel ?? fallbackLocation;
  final hasOwnTarget = sectorLabel != null || (point?.hasCoordinates == true) || defaultTargetPlatform == TargetPlatform.windows;

  return NanoWeatherData(
    temperature: temperature,
    condition: measuredCondition ?? condition,
    humidity: 'Humedad $humidity',
    location: resolvedLocation,
    observedAt: time?.group(2)?.trim() ?? live?.observationTime,
    consultedAt: time != null ? null : live?.lastUpdated,
    isModeled: time?.group(1)?.toLowerCase() == 'modelo open-meteo',
    mapTarget: hasOwnTarget
        ? NanoMapTarget(
            label: resolvedLocation ?? (point?.hasCoordinates == true ? 'Punto del chat' : 'Mapa meteorológico'),
            latitude: point?.latitude,
            longitude: point?.longitude,
            query: point?.hasCoordinates == true ? null : resolvedLocation,
            mode: NanoMapMode.weatherRadar,
          )
        : null,
  );
}

/// Glifo meteorológico sobrio y monocromático sin ticker infinito.
///
/// QUÉ HACE: Renderiza el ícono circular de clima dentro de la tarjeta del Chat.
/// POR QUÉ EXISTE: Reemplaza un `AnimationController.repeat()` perpetuo que seguía
///                 repintando a 60 FPS detrás de modales (`opaque: false`), forzando
///                 recomposiciones continuas del `InAppWebView` (PlatformView) y
///                 elevando la CPU del hilo principal a ~119–159%.
class _AnimatedWeatherGlyph extends StatelessWidget {
  const _AnimatedWeatherGlyph();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colors.onSurface.withValues(alpha: 0.08),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.28),
        ),
      ),
      child: Icon(Icons.cloud_outlined, size: 21, color: colors.onSurface),
    );
  }
}
