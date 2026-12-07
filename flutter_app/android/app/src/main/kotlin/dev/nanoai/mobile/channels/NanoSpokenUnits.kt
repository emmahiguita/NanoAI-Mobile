package dev.nanoai.mobile.channels

/**
 * NanoSpokenUnits — Expansión de unidades meteorológicas, químicas, estadísticas y técnicas.
 *
 * QUÉ HACE:
 * Convierte símbolos y abreviaturas (`km/h`, `µg/m³`, `CO2`, `ppm`, `hPa`, `msnm`, `‰`, `±`, etc.)
 * a español hablado natural antes de expandir números y decimales en [NanoSpokenNumbers].
 *
 * CÓMO FUNCIONA:
 * Aplica reglas ordenadas de más específica a más general usando límites de palabra o dígito
 * previo (`(?<=\d)`) para no alterar palabras normales del español.
 *
 * POR QUÉ EXISTE:
 * Evita lecturas robóticas o deformadas del sintetizador TTS en reportes científicos (< 90 líneas).
 */
internal object NanoSpokenUnits {
    private val rules: List<Pair<Regex, String>> = listOf(
        // Símbolos estadísticos y aproximación
        Regex("""~\s*(?=\d)""") to "aproximadamente ",
        Regex("""±\s*(?=\d)""") to "más o menos ",
        Regex("""(?<=\d)\s*‰""") to " por mil",
        // Meteorología y distancia
        Regex("""\bkm\s*/\s*h\b""", RegexOption.IGNORE_CASE) to "kilómetros por hora",
        Regex("""\bm\s*/\s*s\b""", RegexOption.IGNORE_CASE) to "metros por segundo",
        Regex("""\bmm\s*/\s*15\s*m(?:in)?\b""", RegexOption.IGNORE_CASE) to "milímetros cada quince minutos",
        Regex("""\bmm\s*/\s*h\b""", RegexOption.IGNORE_CASE) to "milímetros por hora",
        Regex("""(?<![\p{L}])1\s+km\b""", RegexOption.IGNORE_CASE) to "un kilómetro",
        Regex("""\bkm\b""", RegexOption.IGNORE_CASE) to "kilómetros",
        Regex("""(?<![\p{L}])1\s+mm\b""", RegexOption.IGNORE_CASE) to "un milímetro",
        Regex("""\bmm\b""", RegexOption.IGNORE_CASE) to "milímetros",
        Regex("""(?<=\d)\s*cm\b""", RegexOption.IGNORE_CASE) to " centímetros",
        Regex("""\bm\.?\s*s\.?\s*n\.?\s*m\.?\b""", RegexOption.IGNORE_CASE) to "metros sobre el nivel del mar",
        Regex("""(?<=\d)\s*m\b""") to " metros",
        Regex("""\bhPa\b""", RegexOption.IGNORE_CASE) to "hectopascales",
        Regex("""\bmmHg\b""", RegexOption.IGNORE_CASE) to "milímetros de mercurio",
        Regex("""°\s*C\b""", RegexOption.IGNORE_CASE) to " grados Celsius",
        Regex("""°\s*F\b""", RegexOption.IGNORE_CASE) to " grados Fahrenheit",
        Regex("""\bráf\.""", RegexOption.IGNORE_CASE) to "ráfagas",
        Regex("""\bpluv\.""", RegexOption.IGNORE_CASE) to "pluviómetro",
        // Química, calidad del aire y laboratorio
        Regex("""\bPM\s*2[.,]5\b""", RegexOption.IGNORE_CASE) to "material particulado 2,5",
        Regex("""\bPM\s*10\b""", RegexOption.IGNORE_CASE) to "material particulado 10",
        Regex("""[µμu]g\s*/\s*m[³3]""", RegexOption.IGNORE_CASE) to "microgramos por metro cúbico",
        Regex("""\bmg\s*/\s*[lL]\b""") to "miligramos por litro",
        Regex("""\bmol\s*/\s*[lL]\b""", RegexOption.IGNORE_CASE) to "moles por litro",
        Regex("""\bppm\b""", RegexOption.IGNORE_CASE) to "partes por millón",
        Regex("""\bppb\b""", RegexOption.IGNORE_CASE) to "partes por mil millones",
        Regex("""\bCO[₂2]\b""") to "dióxido de carbono",
        Regex("""\bNO[₂2]\b""") to "dióxido de nitrógeno",
        Regex("""\bSO[₂2]\b""") to "dióxido de azufre",
        Regex("""\bO[₃3]\b""") to "ozono",
        // Datos técnicos y conectividad
        Regex("""(?<=\d)\s*Mbps\b""", RegexOption.IGNORE_CASE) to " megabits por segundo",
        Regex("""(?<=\d)\s*ms\b""") to " milisegundos",
        Regex("""(?<=\d)\s*GHz\b""", RegexOption.IGNORE_CASE) to " gigahercios",
        Regex("""(?<=\d)\s*MHz\b""", RegexOption.IGNORE_CASE) to " megahercios",
        Regex("""(?<=\d)\s*kHz\b""", RegexOption.IGNORE_CASE) to " kilohercios",
        Regex("""(?<=\d)\s*Hz\b""", RegexOption.IGNORE_CASE) to " hercios",
        Regex("""(?<=\d)\s*GB\b""") to " gigabytes",
        Regex("""(?<=\d)\s*MB\b""") to " megabytes",
        Regex("""(?<=\d)\s*KB\b""") to " kilobytes",
    )

    fun expand(text: String): String {
        var out = text
        for ((pattern, spoken) in rules) {
            out = pattern.replace(out, spoken)
        }
        return out
    }
}
