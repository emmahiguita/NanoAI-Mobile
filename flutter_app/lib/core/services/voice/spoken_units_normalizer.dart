// spoken_units_normalizer.dart — Expansión profesional de unidades científicas para voz (iOS/Android/Windows).
// QUÉ HACE:
// Traduce abreviaturas meteorológicas, químicas, estadísticas y técnicas (`km/h`, `mm/h`, `hPa`,
// `µg/m³`, `dBZ`, `PM2.5`, `CO₂`, `pH`, `°C`, `±`, `≤`, `≥`) a español hablado natural.
//
// CÓMO FUNCIONA:
// Aplica patrones ordenados de mayor a menor especificidad (compuestas como `km/h` y `µg/m³`
// antes de simples como `km`, `mm`, `m` o `/`), respetando singular/plural cuando el valor es 1.
//
// POR QUÉ EXISTE:
// Garantiza paridad total en iOS (`AVSpeechSynthesizer`) y Piper/VITS con la normalización nativa
// de Android (`NanoSpokenUnits.kt`), evitando lecturas literales o huecos al narrar el radar (< 115 líneas).
library;

/// Expande unidades meteorológicas, químicas y estadísticas antes de leer texto en voz alta.
abstract final class SpokenUnitsNormalizer {
  static final _compound = <(RegExp, String)>[
    (RegExp(r'(?<=\d)\s*°\s*[cC]\b'), ' grados Celsius'),
    (RegExp(r'(?<=\d)\s*°\s*[fF]\b'), ' grados Fahrenheit'),
    (RegExp(r'(?<=\d)\s*km/h\b', caseSensitive: false), ' kilómetros por hora'),
    (RegExp(r'(?<=\d)\s*mm/h\b', caseSensitive: false), ' milímetros por hora'),
    (RegExp(r'(?<=\d)\s*mm/15\s*m(?:in)?\b', caseSensitive: false), ' milímetros en quince minutos'),
    (RegExp(r'(?<=\d)\s*m/s\b', caseSensitive: false), ' metros por segundo'),
    (RegExp(r'(?<=\d)\s*(?:µg|ug)/m[³3]\b', caseSensitive: false), ' microgramos por metro cúbico'),
    (RegExp(r'(?<=\d)\s*mg/m[³3]\b', caseSensitive: false), ' miligramos por metro cúbico'),
    (RegExp(r'(?<=\d)\s*mg/[lL]\b'), ' miligramos por litro'),
    (RegExp(r'(?<=\d)\s*J/kg\b', caseSensitive: false), ' julios por kilogramo'),
    (RegExp(r'(?<=\d)\s*W/m[²2]\b', caseSensitive: false), ' vatios por metro cuadrado'),
    (RegExp(r'(?<=\d)\s*hPa\b', caseSensitive: false), ' hectopascales'),
    (RegExp(r'(?<=\d)\s*kPa\b', caseSensitive: false), ' kilopascales'),
    (RegExp(r'(?<=\d)\s*mbar\b', caseSensitive: false), ' milibares'),
    (RegExp(r'(?<=\d)\s*dBZ\b', caseSensitive: false), ' decibelios de reflectividad'),
    (RegExp(r'(?<=\d)\s*dB\b'), ' decibelios'),
    (RegExp(r'(?<=\d)\s*ppm\b', caseSensitive: false), ' partes por millón'),
    (RegExp(r'(?<=\d)\s*ppb\b', caseSensitive: false), ' partes por mil millones'),
  ];

  static final _chemicalAndStats = <(RegExp, String)>[
    (RegExp(r'\bPM\s*2[.,]5\b', caseSensitive: false), 'material particulado dos punto cinco'),
    (RegExp(r'\bPM\s*10\b', caseSensitive: false), 'material particulado diez'),
    (RegExp(r'\bCO[₂2]\b'), 'dióxido de carbono'),
    (RegExp(r'\bNO[₂2]\b'), 'dióxido de nitrógeno'),
    (RegExp(r'\bSO[₂2]\b'), 'dióxido de azufre'),
    (RegExp(r'\bO[₃3]\b'), 'ozono'),
    (RegExp(r'\bH[₂2]O\b'), 'agua'),
    (RegExp(r'\bCH[₄4]\b'), 'metano'),
    (RegExp(r'\bpH\b'), 'pe hache'),
    (RegExp(r'\bCAPE\b'), 'energía convectiva'),
    (RegExp(r'\bAQI\b'), 'índice de calidad del aire'),
    (RegExp(r'\bUV\b'), 'índice ultravioleta'),
    (RegExp(r'±'), ' más o menos '),
    (RegExp(r'≤|<='), ' menor o igual a '),
    (RegExp(r'≥|>='), ' mayor o igual a '),
  ];

  static final _simpleUnit = RegExp(
    r'(\d+(?:[.,]\d+)?)\s*(km|cm|mm|kg|mg|µg|ug|mL|ml|GHz|MHz|kHz|Hz|TB|GB|MB|KB|ms|min|m|g|L|h|s)\b',
  );

  /// Normaliza todas las unidades científicas antes del limpiado genérico de símbolos.
  static String expand(String input) {
    var text = input;
    for (final (re, rep) in _compound) {
      text = text.replaceAll(re, rep);
    }
    for (final (re, rep) in _chemicalAndStats) {
      text = text.replaceAll(re, rep);
    }
    text = text.replaceAllMapped(_simpleUnit, (m) {
      final numTxt = m[1]!;
      final unit = m[2]!;
      final singular = numTxt == '1' || numTxt == '1.0' || numTxt == '1,0';
      return '$numTxt ${_unitWord(unit, singular)}';
    });
    return text;
  }

  static String _unitWord(String u, bool s) => switch (u) {
    'km' => s ? 'kilómetro' : 'kilómetros',
    'cm' => s ? 'centímetro' : 'centímetros',
    'mm' => s ? 'milímetro' : 'milímetros',
    'm' => s ? 'metro' : 'metros',
    'kg' => s ? 'kilogramo' : 'kilogramos',
    'mg' => s ? 'miligramo' : 'miligramos',
    'µg' || 'ug' => s ? 'microgramo' : 'microgramos',
    'g' => s ? 'gramo' : 'gramos',
    'mL' || 'ml' => s ? 'mililitro' : 'mililitros',
    'L' => s ? 'litro' : 'litros',
    'GHz' => s ? 'gigahercio' : 'gigahercios',
    'MHz' => s ? 'megahercio' : 'megahercios',
    'kHz' => s ? 'kilohercio' : 'kilohercios',
    'Hz' => s ? 'hercio' : 'hercios',
    'TB' => s ? 'terabyte' : 'terabytes',
    'GB' => s ? 'gigabyte' : 'gigabytes',
    'MB' => s ? 'megabyte' : 'megabytes',
    'KB' => s ? 'kilobyte' : 'kilobytes',
    'ms' => s ? 'milisegundo' : 'milisegundos',
    'min' => s ? 'minuto' : 'minutos',
    'h' => s ? 'hora' : 'horas',
    's' => s ? 'segundo' : 'segundos',
    _ => u,
  };
}
