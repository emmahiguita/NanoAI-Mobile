package dev.nanoai.mobile.services

/**
 * QUÉ HACE: Protege la privacidad del usuario en el subsistema de accesibilidad.
 * CÓMO FUNCIONA:
 * 1. Identifica y excluye paquetes altamente sensibles (gestores de contraseñas y billeteras).
 * 2. Redacta automáticamente cualquier campo marcado con `isPassword` o entrada secreta.
 * POR QUÉ:
 * Evita la captura accidental de credenciales o datos financieros sin alterar la automatización
 * en apps de mensajería (WhatsApp, Telegram, SMS), navegadores o herramientas de trabajo.
 */
internal object AccessibilitySecurityGuard {
    private val EXCLUDED_PACKAGES = setOf(
        "com.google.android.apps.walletnfcrel",
        "com.x8bit.bitwarden",
        "com.onepassword.android",
        "com.dashlane",
        "com.lastpass.lpandroid",
        "com.android.keychain",
        "com.google.android.gms.auth",
        "com.nordpass.android",
        "keepass2android.keepass2android",
    )

    fun isExcludedPackage(packageName: String): Boolean {
        if (packageName.isBlank()) return false
        val pkg = packageName.lowercase()
        if (EXCLUDED_PACKAGES.contains(pkg)) return true
        return pkg.contains(".bank") || pkg.contains(".banco") || pkg.contains(".banca")
    }

    private val OTP_CONTEXT_REGEX = Regex(
        """((?:c[oó]digo|code|otp|pin|verificaci[oó]n|whatsapp|clave)\D{0,25})(\d{3}[-\s]?\d{3}|\d{4,8})""",
        RegexOption.IGNORE_CASE,
    )

    fun redactSensitiveText(text: String): String {
        if (text.isEmpty()) return text
        return OTP_CONTEXT_REGEX.replace(text) { m -> "${m.groupValues[1]}<redacted_otp>" }
    }

    fun sanitizeNodeText(rawText: String, isPassword: Boolean, emptyEditor: Boolean): String {
        if (isPassword) return "<redacted_password>"
        if (emptyEditor) return ""
        return redactSensitiveText(rawText)
    }
}
