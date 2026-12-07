import 'package:flutter_test/flutter_test.dart';
import 'package:nanoai/core/services/external_api_inference_adapter.dart';

void main() {
  test('detecta el cliente Nano y evita usarlo como proveedor recursivo', () {
    const source = '''
#!/bin/sh
B_HOST="127.0.0.1"
B_PORT="7788"
printf "Nano Antigravity CLI"
''';

    expect(
      ExternalApiInferenceAdapter.isNanoBridgeScriptSource(source),
      isTrue,
    );
  });

  test('no confunde un CLI externo independiente con el bridge de Nano', () {
    const source = '#!/bin/sh\nexec /opt/antigravity/bin/agy "\$@"';

    expect(
      ExternalApiInferenceAdapter.isNanoBridgeScriptSource(source),
      isFalse,
    );
  });
}
