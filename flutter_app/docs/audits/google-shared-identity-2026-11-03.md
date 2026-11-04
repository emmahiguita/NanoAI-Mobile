# Identidad Google compartida - 2026-11-03

## Causa

El acceso nativo publicaba AuthUser en sessionGateProvider, pero googleAccountProvider
cargaba un segundo perfil desde preferencias y hacia comprobaciones de conectividad.
Ese estado no observaba cambios ni cierre de la sesion canonica. No tenia consumidores
activos ni pruebas que dependieran del notifier anterior, comprobado por referencias.

## Implementacion

- googleAccountProvider es ahora una proyeccion reactiva de sessionGateProvider.
- Solo una sesion autenticada con UID Google activa identityVerified e isConnected.
- Cerrar sesion, cambiar a cuenta local o perder la sesion elimina la identidad proyectada.
- No se restauran datos Google antiguos desde preferencias para acreditar una sesion.
- Perfil y el nuevo bloque de cuenta del menu del navegador consumen esa proyeccion.
- El bloque abre el perfil existente; no crea otro login ni reinicia WebViews o pestanas.
- Preferencias de cloud, agentes y permisos quedan desactivadas en la proyeccion:
  la identidad no acredita autorizacion de servicios ni conectividad de red.

## Limite real

La identidad Google dentro de Nano no constituye cookies autenticadas en sitios web.
No se inyectan tokens, cookies, correo ni scripts de autenticacion en paginas ajenas.
El flujo web existente y su almacen de cookies conservan su propiedad y ciclo de vida.
Google exige agentes admitidos para OAuth: https://developers.google.com/identity/protocols/oauth2/native-app
No se afirma SSO automatico de WebView ni autorizacion de Drive/Gmail/Sheets.

## Verificacion

Analisis estatico de cinco archivos: sin incidencias. Diff sin errores de espacios.
Archivos afectados por debajo de 200 lineas. Sin pruebas ni recorridos de dispositivo.
No se iniciaron sesiones, no se compartieron datos con webs ni se tocaron cuentas.
Graphify sin salida: se interrumpio; indice pendiente de actualizacion.

Compilado fullSideload debug arm64 correctamente (59.2 s).
Instalado en OPPO con adb install -r -t: Success, datos conservados.
SHA256: C426070F294723D56CA5A6DF0D23EA8AB63670F71366D55CC7D593B08B6E01EB.
Verificacion interactiva de cambio/cierre de cuenta pendiente, sin tocar cuentas reales.
