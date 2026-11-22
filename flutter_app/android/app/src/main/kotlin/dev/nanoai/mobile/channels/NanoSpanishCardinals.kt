package dev.nanoai.mobile.channels

/** Cardinales españoles exactos para los enteros que recibe el lector. */
internal object NanoSpanishCardinals {
    private val small = listOf(
        "cero", "uno", "dos", "tres", "cuatro", "cinco", "seis", "siete", "ocho", "nueve",
        "diez", "once", "doce", "trece", "catorce", "quince", "dieciséis", "diecisiete",
        "dieciocho", "diecinueve", "veinte", "veintiuno", "veintidós", "veintitrés",
        "veinticuatro", "veinticinco", "veintiséis", "veintisiete", "veintiocho", "veintinueve",
    )
    private val tens = listOf("", "", "", "treinta", "cuarenta", "cincuenta", "sesenta",
        "setenta", "ochenta", "noventa")
    private val hundreds = listOf("", "ciento", "doscientos", "trescientos", "cuatrocientos",
        "quinientos", "seiscientos", "setecientos", "ochocientos", "novecientos")

    /** Usa la escala larga española y conserva el valor entero sin convertirlo a Double. */
    fun read(value: Long): String = when {
        value < 30 -> small[value.toInt()]
        value < 100 -> {
            val units = value % 10
            tens[(value / 10).toInt()] + if (units == 0L) "" else " y ${read(units)}"
        }
        value < 1_000 -> {
            if (value == 100L) "cien"
            else appendRemainder(hundreds[(value / 100).toInt()], value % 100)
        }
        value < 1_000_000 -> {
            val group = value / 1_000
            val prefix = if (group == 1L) "mil" else "${beforeNoun(read(group))} mil"
            appendRemainder(prefix, value % 1_000)
        }
        value < 1_000_000_000_000L -> group(value, 1_000_000, "millón", "millones")
        else -> group(value, 1_000_000_000_000L, "billón", "billones")
    }

    /** Aplica la forma corta de uno antes de mil, millones y billones. */
    private fun beforeNoun(text: String): String = when {
        text.endsWith("veintiuno") -> text.removeSuffix("veintiuno") + "veintiún"
        text.endsWith("uno") -> text.removeSuffix("uno") + "un"
        else -> text
    }

    private fun group(value: Long, unit: Long, singular: String, plural: String): String {
        val count = value / unit
        val prefix = if (count == 1L) "un $singular" else "${beforeNoun(read(count))} $plural"
        return appendRemainder(prefix, value % unit)
    }

    private fun appendRemainder(prefix: String, rest: Long): String =
        if (rest == 0L) prefix else "$prefix ${read(rest)}"
}
