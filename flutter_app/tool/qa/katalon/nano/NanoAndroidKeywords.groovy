package nano

import com.kms.katalon.core.annotation.Keyword
import groovy.json.JsonSlurper
import java.util.concurrent.TimeUnit

/** Ejecuta el mismo caso local desde una suite Katalon. */
class NanoAndroidKeywords {
    /** Delega al PC y devuelve el resultado verificado del ejecutor compartido. */
    @Keyword
    Map setTextVerified(String python, String runner, String caseFile, String serial, String packageName) {
        def process = new ProcessBuilder(python, runner, '--case', caseFile,
            '--serial', serial, '--package', packageName, '--reset').redirectErrorStream(true).start()
        try {
            if (!process.waitFor(60, TimeUnit.SECONDS)) {
                throw new IllegalStateException('Tiempo de espera del caso Nano agotado')
            }
            if (process.exitValue() != 0) {
                throw new IllegalStateException('Nano no pudo verificar la escritura')
            }
            return new JsonSlurper().parseText(process.inputStream.getText('UTF-8')) as Map
        } finally {
            if (process.isAlive()) process.destroyForcibly()
        }
    }
}
