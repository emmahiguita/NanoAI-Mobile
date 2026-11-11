part of 'chat_messages.dart';

extension _MessageBubbleAssistantLayout on MessageBubble {
  /// Construye la tarjeta de respuesta del asistente aprovechando todo el ancho útil.
  ///
  /// Integra el avatar [NanoBrandAvatar] en el encabezado interno de la tarjeta
  /// junto al modelo y la hora, eliminando la columna lateral izquierda de 36 dp
  /// que comprimía tablas y bloques extensos en pantallas móviles.
  Widget _buildAssistantMessage(BuildContext context) {
    final colors = Theme.of(context).extension<NanoThemeExtension>()!.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final time =
        '${timestamp.hour.toString().padLeft(2, '0')}:${timestamp.minute.toString().padLeft(2, '0')}';
    final displayModel = source == MessageSource.device
        ? 'Nano Asistente'
        : (model.isEmpty ? 'Nano AI' : model);
    final liveWeather = isLatest
        ? AmbientContextService.instance.latestForUi
        : null;
    final weather = liveWeather == null
        ? NanoRichWeatherCard.parse(text)
        : NanoWeatherData.fromAmbient(liveWeather);
    final liveArea =
        '${liveWeather?.providerArea ?? ''} ${liveWeather?.location ?? ''}'
            .toLowerCase();
    final showSiata =
        NanoSiataRadarCard.shouldShow(text) ||
        (weather != null &&
            (liveArea.contains('medellín') ||
                liveArea.contains('medellin') ||
                liveArea.contains('valle de aburrá') ||
                liveArea.contains('valle de aburra')));

    return Padding(
      padding: const EdgeInsets.only(bottom: 12, left: 2, right: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      colors.surface.withValues(alpha: isDark ? 0.82 : 0.94),
                      colors.backgroundElevated.withValues(
                        alpha: isDark ? 0.78 : 0.96,
                      ),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: colors.outlineVariant.withValues(alpha: 0.72),
                    width: 0.8,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: colors.background.withValues(
                        alpha: isDark ? 0.18 : 0.05,
                      ),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        NanoBrandAvatar(
                          size: 18,
                          isError: isError,
                          primaryColor: isError ? colors.error : colors.primary,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            displayModel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          time,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 1),
                    _buildAiBody(context, text),
                    if (weather != null) ...[
                      const SizedBox(height: 10),
                      NanoRichWeatherCard(data: weather),
                    ],
                    if (showSiata) ...[
                      const SizedBox(height: 10),
                      const NanoSiataRadarCard(),
                    ],
                    const SizedBox(height: 8),
                    _buildAssistantActions(
                      context,
                      colors,
                      isDark,
                      time,
                      displayModel,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (suggestions.isNotEmpty) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: _buildAssistantSuggestions(context, colors, isDark),
            ),
          ],
        ],
      ),
    );
  }
}
