part of 'chat_messages.dart';

extension _MessageBubbleAssistantLayout on MessageBubble {
  /// Presenta la respuesta a ancho completo con tarjetas enriquecidas sin duplicados.
  ///
  /// Prioriza tarjeta meteorológica (que ya integra botón de mapa modal), luego
  /// radar SIATA cuando no hubo métricas parseadas, y por último tarjeta de mapa
  /// general ([NanoChatMapCard]) para coordenadas, direcciones o enlaces de Maps.
  Widget _buildAssistantMessage(BuildContext context) {
    final displayModel = source == MessageSource.device
        ? 'Nano Asistente'
        : (model.isEmpty ? 'Nano' : model);
    final imageMedia = NanoChatImageCard.parse(text);
    final bodyText = imageMedia != null
        ? NanoChatImageCard.stripMarker(text)
        : text;
    final weather = NanoRichWeatherCard.parse(bodyText);
    final isWindows = Theme.of(context).platform == TargetPlatform.windows;
    final radarIntent = NanoSiataRadarCard.shouldShow(bodyText);
    final showSiata = !isWindows && radarIntent;
    final mapTarget = (weather == null && !showSiata)
        ? NanoMapQueryParser.parse(bodyText) ??
              (isWindows && radarIntent
                  ? const NanoMapTarget(
                      label: 'Radar meteorológico',
                      mode: NanoMapMode.weatherRadar,
                    )
                  : null)
        : null;

    return Padding(
      padding: const EdgeInsets.only(bottom: NanoSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (bodyText.isNotEmpty) _buildAiBody(context, bodyText),
          if (imageMedia != null) ...[
            const SizedBox(height: NanoSpacing.md),
            NanoChatImageCard(
              filePath: imageMedia.filePath,
              caption: imageMedia.caption,
            ),
          ],
          if (weather != null) ...[
            const SizedBox(height: NanoSpacing.md),
            NanoRichWeatherCard(data: weather),
          ],
          if (showSiata) ...[
            const SizedBox(height: NanoSpacing.md),
            NanoSiataRadarCard(key: ValueKey('siata_${bodyText.hashCode}'), sourceText: bodyText),
          ],
          if (mapTarget != null) ...[
            const SizedBox(height: NanoSpacing.md),
            NanoChatMapCard(target: mapTarget),
          ],
          const SizedBox(height: NanoSpacing.sm),
          _buildAssistantActions(context, displayModel),
          if (suggestions.isNotEmpty) ...[
            const SizedBox(height: NanoSpacing.sm),
            _buildAssistantSuggestions(),
          ],
        ],
      ),
    );
  }
}
