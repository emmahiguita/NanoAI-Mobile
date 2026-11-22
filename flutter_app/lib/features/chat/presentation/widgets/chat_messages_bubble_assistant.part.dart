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
    final weather = NanoRichWeatherCard.parse(text);
    final showSiata = NanoSiataRadarCard.shouldShow(text);
    final mapTarget = (weather == null && !showSiata)
        ? NanoMapQueryParser.parse(text)
        : null;

    return Padding(
      padding: const EdgeInsets.only(bottom: NanoSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildAiBody(context, text),
          if (weather != null) ...[
            const SizedBox(height: NanoSpacing.md),
            NanoRichWeatherCard(data: weather),
          ],
          if (showSiata) ...[
            const SizedBox(height: NanoSpacing.md),
            const NanoSiataRadarCard(),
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
