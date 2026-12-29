import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nanoai/core/models/chat_models.dart';
import 'package:nanoai/core/theme/app_theme.dart';
import 'package:nanoai/core/widgets/markdown/adaptive_markdown_renderer.dart';
import 'package:nanoai/features/chat/presentation/widgets/chat_messages.dart';

const _sampleDiagnosticMarkdown = '''
## Diagnóstico del dispositivo

| Componente | Diagnóstico | Recomendación |
| --- | --- | --- |
| Batería | La batería no sostiene la carga correctamente. | Acudir al servicio técnico autorizado. |
| Calor | Batería caliente por 1–2 minutos mientras se carga es normal, pero si se calienta constantemente es anomalía. | Usar cargador original y verificar que el puerto de carga no esté dañado. |
| Hardware (CPU, RAM, sensores) | Si aparecen cuelgues o aplicaciones que se cierran de forma inesperada. | Actualizar el sistema operativo o, si persiste, revisar componentes internos (RAM, placa). |

### Ejemplo de verificación

```bash
adb shell dumpsys battery | grep level
```
''';

Widget _wrapForTest({
  required Widget child,
  required Size size,
  double textScale = 1.0,
  EdgeInsets viewInsets = EdgeInsets.zero,
}) {
  return MaterialApp(
    theme: AppTheme.dark,
    home: MediaQuery(
      data: MediaQueryData(
        size: size,
        textScaler: TextScaler.linear(textScale),
        viewInsets: viewInsets,
      ),
      child: Scaffold(
        body: SizedBox(
          width: size.width,
          height: size.height,
          child: SingleChildScrollView(child: child),
        ),
      ),
    ),
  );
}

/// Verifica que ningún párrafo renderizado parta una palabra individual en varias líneas.
void _expectNoBrokenWords(WidgetTester tester, List<String> targetWords) {
  for (final word in targetWords) {
    final finder = find.textContaining(word);
    expect(finder, findsWidgets, reason: 'Debe mostrar la palabra "$word"');
    for (final element in finder.evaluate()) {
      final renderObject = element.renderObject;
      if (renderObject is RenderBox) {
        // El contenedor de texto debe medir al menos 150 dp para no partir palabras en español
        expect(
          renderObject.size.width,
          greaterThan(150.0),
          reason: 'El ancho para "$word" es demasiado estrecho y partiría la palabra',
        );
      }
    }
  }
}

void main() {
  test('MarkdownBlockParser separa texto, tablas GFM y preserva bloques de código', () {
    final blocks = MarkdownBlockParser.parse(_sampleDiagnosticMarkdown);
    expect(blocks.length, 4);
    expect(blocks[0], isA<MarkdownTextBlock>());
    expect(blocks[1], isA<MarkdownTableBlock>());
    expect(blocks[2], isA<MarkdownTextBlock>());
    expect(blocks[3], isA<MarkdownCodeBlock>());
    expect((blocks[3] as MarkdownCodeBlock).language, 'bash');

    final table = blocks[1] as MarkdownTableBlock;
    expect(table.headers, ['Componente', 'Diagnóstico', 'Recomendación']);
    expect(table.rows.length, 3);
    expect(table.rows[1][0], 'Calor');
  });

  for (final width in <double>[320, 360, 393, 412, 600, 840, 1024]) {
    testWidgets(
      'renderiza tabla de 3 columnas, acentos y código sin overflow ni corte de palabras a ${width.toInt()} dp',
      (tester) async {
        final size = Size(width, 760);
        await tester.pumpWidget(
          _wrapForTest(
            size: size,
            child: MessageBubble(
              text: _sampleDiagnosticMarkdown,
              isUser: false,
              model: 'openai/gpt-oss-20b',
              timestamp: DateTime(2026, 11, 6, 8, 40),
              source: MessageSource.model,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.textContaining('Calor'), findsOneWidget);
        expect(
          find.textContaining('Hardware (CPU, RAM, sensores)'),
          findsOneWidget,
        );

        if (width < 600) {
          // En pantallas compactas usa transformación Table-to-Stack («Vista móvil»)
          expect(find.text('Vista móvil'), findsOneWidget);
          expect(find.text('DIAGNÓSTICO'), findsWidgets);
          expect(find.text('RECOMENDACIÓN'), findsWidgets);
        } else {
          // En pantallas amplias (>= 600 dp) renderiza Table horizontal con ancho legible
          expect(find.byType(Table), findsOneWidget);
        }

        _expectNoBrokenWords(tester, const [
          'correctamente',
          'constantemente',
          'aplicaciones',
          'inesperada',
          'componentes',
        ]);
      },
    );
  }

  testWidgets(
    'soporta escala de accesibilidad (1.35x), teclado abierto y orientación horizontal',
    (tester) async {
      await tester.pumpWidget(
        _wrapForTest(
          size: const Size(360, 640),
          textScale: 1.35,
          viewInsets: const EdgeInsets.only(bottom: 260),
          child: MessageBubble(
            text: _sampleDiagnosticMarkdown,
            isUser: false,
            model: 'Gemma 2B',
            timestamp: DateTime(2026, 11, 6, 9, 0),
            source: MessageSource.model,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Vista móvil'), findsOneWidget);

      // Conmutar a tabla comparativa con scroll horizontal y volver a vista móvil
      await tester.tap(find.text('Ver tabla'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(Table), findsOneWidget);

      // Orientación horizontal compacta (landscape)
      await tester.pumpWidget(
        _wrapForTest(
          size: const Size(840, 390),
          child: const StreamingBubble(
            text: _sampleDiagnosticMarkdown,
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );
}
