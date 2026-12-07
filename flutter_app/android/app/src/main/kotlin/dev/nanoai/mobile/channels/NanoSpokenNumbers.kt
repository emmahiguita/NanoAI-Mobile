package dev.nanoai.mobile.channels

import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.util.Locale

/** Convierte formatos escritos a español hablado antes de entregarlos al sintetizador. */
internal object NanoSpokenNumbers {
    private val locale = Locale.forLanguageTag("es-CO")
    private val month = DateTimeFormatter.ofPattern("MMMM", locale)
    private val date = Regex("""(?<![\p{L}\d])(?:(\d{4})-(\d{2})-(\d{2})|(\d{1,2})([/.-])(\d{1,2})\5(\d{4}))(?![\p{L}\d])""")
    private val time = Regex("""(?<![\p{L}\d:])(\d{1,2}):([0-5]\d)(?:\s*([ap])\s*\.?\s*m\.?)?(?![\p{L}\d:])""", RegexOption.IGNORE_CASE)
    private val number = Regex("""(?<![\p{L}\d_])([+−-]?\d+(?:[.,]\d+)*)([ \u00a0]*%)?(?![\p{L}\d_])""")
    private val unitRules: List<Pair<Regex, String>> = listOf(
        Regex("""~\s*(?=\d)""") to "aproximadamente ",
        Regex("""\bkm\s*/\s*h\b""", RegexOption.IGNORE_CASE) to "kilómetros por hora",
        Regex("""\bm\s*/\s*s\b""", RegexOption.IGNORE_CASE) to "metros por segundo",
        Regex("""\bmm\s*/\s*15\s*m(?:in)?\b""", RegexOption.IGNORE_CASE) to "milímetros cada quince minutos",
        Regex("""\bmm\s*/\s*h\b""", RegexOption.IGNORE_CASE) to "milímetros por hora",
        Regex("""(?<![\p{L}])1\s+km\b""", RegexOption.IGNORE_CASE) to "un kilómetro",
        Regex("""\bkm\b""", RegexOption.IGNORE_CASE) to "kilómetros",
        Regex("""(?<![\p{L}])1\s+mm\b""", RegexOption.IGNORE_CASE) to "un milímetro",
        Regex("""\bmm\b""", RegexOption.IGNORE_CASE) to "milímetros",
        Regex("""\bhPa\b""", RegexOption.IGNORE_CASE) to "hectopascales",
        Regex("""°\s*C\b""", RegexOption.IGNORE_CASE) to " grados Celsius",
        Regex("""°\s*F\b""", RegexOption.IGNORE_CASE) to " grados Fahrenheit",
        Regex("""\bPM\s*2[.,]5\b""", RegexOption.IGNORE_CASE) to "material particulado 2,5",
        Regex("""\bráf\.""", RegexOption.IGNORE_CASE) to "ráfagas",
        Regex("""\bpluv\.""", RegexOption.IGNORE_CASE) to "pluviómetro",
    )

    /** El orden impide que una fecha o una hora se divida en números sueltos. */
    fun expand(text: String): String {
        var withUnits = text
        for ((pattern, spoken) in unitRules) {
            withUnits = pattern.replace(withUnits, spoken)
        }
        val dates = date.replace(withUnits) { match ->
            val parts = match.groupValues
            val iso = parts[1].isNotEmpty()
            val year = (if (iso) parts[1] else parts[7]).toInt()
            val monthNumber = (if (iso) parts[2] else parts[6]).toInt()
            val day = (if (iso) parts[3] else parts[4]).toInt()
            runCatching {
                val value = LocalDate.of(year, monthNumber, day)
                "${NanoSpanishCardinals.read(day.toLong())} de ${month.format(value)} de ${NanoSpanishCardinals.read(year.toLong())}"
            }.getOrDefault(match.value)
        }
        val times = time.replace(dates) { match ->
            val hour = match.groupValues[1].toInt()
            val minute = match.groupValues[2].toInt()
            val period = match.groupValues[3].lowercase(Locale.ROOT)
            if (hour > 23 || (period.isNotEmpty() && hour !in 1..12)) {
                match.value
            } else {
                spokenTime(hour, minute, period)
            }
        }
        return number.replace(times) { match ->
            val value = numericWords(match.groupValues[1])
            if (match.groupValues[2].isNotEmpty()) "$value por ciento" else value
        }
    }

    /** Lee horas de 24 horas y sufijos a. m./p. m. sin vocalizar los puntos. */
    private fun spokenTime(hour: Int, minute: Int, period: String): String {
        val h24 = when (period) {
            "a" -> hour % 12
            "p" -> hour % 12 + 12
            else -> hour
        }
        val h12 = (h24 + 11) % 12 + 1
        val hourText = if (h12 == 1) "una" else NanoSpanishCardinals.read(h12.toLong())
        val minutes = if (minute == 0) " en punto" else " y ${NanoSpanishCardinals.read(minute.toLong())}"
        val timeOfDay = when {
            h24 < 6 -> "madrugada"
            h24 < 12 -> "mañana"
            h24 < 19 -> "tarde"
            else -> "noche"
        }
        if (minute == 0 && h24 == 0) return "doce de la noche"
        if (minute == 0 && h24 == 12) return "doce del mediodía"
        return "$hourText$minutes de la $timeOfDay"
    }

    /** Distingue agrupación de miles, coma decimal y ceros significativos. */
    private fun numericWords(raw: String): String {
        val sign = when (raw.first()) {
            '-', '−' -> "menos "
            '+' -> "más "
            else -> ""
        }
        val unsigned = if (sign.isEmpty()) raw else raw.substring(1)
        val dot = unsigned.lastIndexOf('.')
        val comma = unsigned.lastIndexOf(',')
        if (dot < 0 && comma < 0) return sign + integer(unsigned)
        val groups = unsigned.split('.', ',')
        val grouped = groups.first().length in 1..3 && groups.first().first() != '0' &&
            groups.drop(1).all { it.length == 3 }
        if (grouped && (comma < 0 || (dot < 0 && groups.size > 2))) {
            return sign + integer(groups.joinToString(""))
        }
        val index = maxOf(dot, comma)
        val sameSeparator = unsigned[index]
        if (unsigned.count { it == sameSeparator } > 1) {
            return sign + groups.joinToString(", ") { integer(it) }
        }
        val whole = unsigned.substring(0, index).replace(".", "").replace(",", "")
        val fraction = unsigned.substring(index + 1)
        return sign + integer(whole) + " coma " + digits(fraction)
    }

    private fun integer(value: String): String {
        if (value.length > 15 || (value.length > 1 && value.startsWith('0'))) {
            return digits(value)
        }
        return value.toLongOrNull()?.let { NanoSpanishCardinals.read(it) } ?: value
    }

    private fun digits(value: String): String =
        value.map { NanoSpanishCardinals.read(it.digitToInt().toLong()) }.joinToString(" ")
}
