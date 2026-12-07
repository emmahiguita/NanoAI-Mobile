import 'package:flutter_test/flutter_test.dart';
import 'package:nanoai/features/terminal/agy_script_source.dart';

void main() {
  group('AgyScriptSource', () {
    const script = AgyScriptSource.bashScript;

    test('no fabrica una respuesta cuando el motor no responde', () {
      expect(
        script,
        isNot(contains('procesado correctamente por Antigravity')),
      );
      expect(script, contains('Motor Nano no disponible'));
    });

    test('no dibuja una copia pixelada del logo dentro del PTY', () {
      expect(script, isNot(contains('████')));
      expect(script, isNot(contains('gemini-3.8-flash-high')));
    });

    test('el modo headless consulta el bridge y no devuelve el prompt', () {
      final headless = script.substring(script.indexOf('-p|--prompt)'));

      expect(headless, contains(r'_query_json "$2"'));
      expect(headless, isNot(contains('"result":"%s"')));
    });

    test(
      'conserva el último renglón aunque HTTP no termine en salto de línea',
      () {
        expect(
          script,
          contains(r'''while IFS= read -r line || [ -n "$line" ]; do'''),
        );
      },
    );

    test('modelos y MCP no se anuncian mediante catálogos estáticos', () {
      expect(script, isNot(contains('gemini-3.8-flash-high')));
      expect(script, isNot(contains('StitchMCP')));
      expect(script, contains('/agy/models?format=text'));
      expect(script, contains('/agy/status?format=text'));
    });
  });
}
