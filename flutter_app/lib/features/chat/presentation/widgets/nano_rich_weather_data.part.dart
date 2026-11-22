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
  });

  final String temperature;
  final String condition;
  final String humidity;
  final String? location;
  final String? observedAt;
  final DateTime? consultedAt;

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

/// Glifo meteorológico sobrio y monocromático que respeta movimiento reducido.
class _AnimatedWeatherGlyph extends StatefulWidget {
  const _AnimatedWeatherGlyph();

  @override
  State<_AnimatedWeatherGlyph> createState() => _AnimatedWeatherGlyphState();
}

class _AnimatedWeatherGlyphState extends State<_AnimatedWeatherGlyph>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    final shouldRun = !_reduceMotion && TickerMode.of(context);
    if (shouldRun && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!shouldRun && _controller.isAnimating) {
      _controller.stop();
      _controller.value = 0.5;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final value = _reduceMotion ? 0.5 : _controller.value;
          return Transform.translate(
            offset: Offset(0, -1.2 * value),
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.onSurface.withValues(alpha: 0.06 + (value * 0.04)),
                border: Border.all(
                  color: colors.outlineVariant.withValues(alpha: 0.28),
                ),
              ),
              child: Icon(
                Icons.cloud_outlined,
                size: 21,
                color: colors.onSurface,
              ),
            ),
          );
        },
      ),
    );
  }
}
