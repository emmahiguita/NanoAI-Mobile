// NanoBotSecurityKeywords.groovy — Keyword Katalon para la suite Bot Studio & Security Engine.
// QUÉ HACE: Expone `@Keyword runBotSecuritySuite` para ejecutar desde Katalon Studio el runner
//   compartido ARTEMIS Turbo (`bot_security_e2e_test.py`) sobre un Android real.
// CÓMO FUNCIONA: Lanza el proceso Python con timeout de 120s, parsea el JSON verificado y libera
//   el subproceso en `finally` para evitar procesos huérfanos.
// POR QUÉ EXISTE: Unifica ejecución CLI, ARTEMIS y Katalon Studio bajo un único contrato (< 45L).
package nano

import com.kms.katalon.core.annotation.Keyword
import groovy.json.JsonSlurper
import java.util.concurrent.TimeUnit

class NanoBotSecurityKeywords {
    /** Ejecuta la suite completa de Bot Studio (BotGuard, Wi-Fi, Probe, CSPRNG, Multi-IA). */
    @Keyword
    Map runBotSecuritySuite(String python, String runner, String serial) {
        def process = new ProcessBuilder(python, runner, '--serial', serial)
            .redirectErrorStream(true)
            .start()
        try {
            if (!process.waitFor(120, TimeUnit.SECONDS)) {
                throw new IllegalStateException('Tiempo agotado en NanoBotSecurityKeywords')
            }
            def output = process.inputStream.getText('UTF-8')
            def parsed = new JsonSlurper().parseText(output) as Map
            if (process.exitValue() != 0 || parsed['allPassed'] != true) {
                throw new IllegalStateException("Falló suite Bot Security: ${output}")
            }
            return parsed
        } finally {
            if (process.isAlive()) process.destroyForcibly()
        }
    }
}
