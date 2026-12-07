import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nanoai/core/models/chat_models.dart';
import 'package:nanoai/core/theme/app_theme.dart';
import 'package:nanoai/features/chat/presentation/widgets/chat_messages.dart';
import 'package:nanoai/features/chat/presentation/widgets/nano_rich_weather_card.dart';
import 'package:nanoai/features/chat/presentation/widgets/nano_siata_radar_card.dart';

void main() {
  test('weather card only exists when the response contains real values', () {
    expect(
      NanoRichWeatherCard.parse(
        'En Medellín el clima suele estar entre 18°C y 25°C con humedad alta.',
      ),
      isNull,
    );

    final data = NanoRichWeatherCard.parse(
      'La temperatura actual es 18°C, hay lluvia y humedad del 82%.',
    );
    expect(data?.temperature, '18°C');
    expect(data?.humidity, 'Humedad 82%');
  });

  test('SIATA card is limited to rain questions about its coverage area', () {
    expect(
      NanoSiataRadarCard.shouldShow('¿Está lloviendo en Medellín?'),
      isTrue,
    );
    expect(
      NanoSiataRadarCard.shouldShow('¿Está lloviendo en Bogotá?'),
      isFalse,
    );
  });

  testWidgets('assistant weather response keeps readable width on a phone', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: MediaQuery(
          data: const MediaQueryData(size: Size(320, 640)),
          child: Scaffold(
            body: SizedBox(
              width: 320,
              child: MessageBubble(
                text:
                    'En Medellín la temperatura actual es 18°C. Hay lluvia moderada y humedad del 82%.',
                isUser: false,
                model: 'Gemma local',
                timestamp: DateTime(2026, 10, 9, 10, 30),
                source: MessageSource.model,
              ),
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('18°C'), findsOneWidget);
    expect(find.text('Humedad 82%'), findsOneWidget);
    expect(find.text('Radar de lluvia y nubes'), findsOneWidget);
  });

  // QUÉ HACE: Reproduce el formato meteorológico mostrado en el panel Chat de Windows.
  // CÓMO: Monta la burbuja a 470 px, como una columna real dentro del workspace triple.
  // POR QUÉ: Detecta fallos de render y desbordes al compartir ventana con dashboard y navegador.
  testWidgets('desktop weather response renders in a split chat pane', (
    tester,
  ) async {
    tester.view.resetPhysicalSize();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark.copyWith(platform: TargetPlatform.windows),
        home: Scaffold(
          body: SizedBox(
            width: 470,
            child: MessageBubble(
              text:
                  'Clima actual en Ubicación de Windows: Niebla; 16.5 °C '
                  '(sens. 18 °C); nubes 100%; humedad 100%; lluvia 0.0 mm; '
                  'viento 3.3 km/h.\n'
                  'Coordenadas: 6.28739, -75.58713\n'
                  'Modelo Open-Meteo: 00:30.\n'
                  'Toca la tarjeta de radar meteorológico abajo para abrir '
                  'el mapa en vivo o en ventana flotante.',
              isUser: false,
              model: 'qwen2.5:9b',
              timestamp: DateTime(2026, 12, 3, 10),
              source: MessageSource.model,
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('16.5°C'), findsOneWidget);
    expect(find.byType(NanoRichWeatherCard), findsOneWidget);
    expect(find.textContaining('Niebla'), findsWidgets);
    expect(find.text('Mapa del clima'), findsOneWidget);
    expect(find.text('No se pudo cargar este contenido.'), findsNothing);
  });
}
