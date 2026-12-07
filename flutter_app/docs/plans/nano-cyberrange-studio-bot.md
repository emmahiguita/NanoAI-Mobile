# Nano CyberRange · auditor de Studio Bot

## Alcance de esta auditoría

Se revisó el bot `bot_cybersecurity_auditor`, sus comandos de seguridad locales,
el flujo ReAct, el acceso desde Bot Studio y el plan adjunto. La implementación
en el árbol de trabajo ya incluye cambios locales no confirmados; este documento
los evalúa como estado actual y no presupone que estén publicados o probados.

## Estado comprobado en el código

| Capacidad | Estado en Nano Mobile | Límite actual |
| --- | --- | --- |
| Auditor web y validación de URL | `BotWebBugNavTool` + Nano Browser/Alpine | Requiere objetivo accesible; no sustituye ZAP ni pentest dinámico completo. |
| Wi‑Fi, vecinos, SSDP/mDNS y UID | Adaptadores Android/Shizuku existentes | Depende de permisos, versión Android y compatibilidad del dispositivo. |
| Captura del propio móvil | Abrir PCAPdroid, iniciar, consultar estado y detener. Al detener se analiza el PCAP local. | Requiere PCAPdroid instalado y permiso de Android. Studio pide confirmación para las propuestas del modelo que abren la app o cambian la captura. |
| Avisos de dependencias | Acción **Consultar OSV** o comando local `osv: Pub paquete versión`. Consulta HTTPS a api.osv.dev sin servidor propio. | Requiere Internet. Hasta tres páginas y 25 enlaces visibles. El resultado identifica avisos publicados sobre la versión indicada. |
| PCAP/PCAPNG | Inspector local en `BotWifiAuditTool` | No equivale a Zeek/Suricata ni a análisis profundo de todos los protocolos. |
| APK/archivos, secretos y criptografía | Analizadores locales invocados por comandos | Análisis estático heurístico; no ejecución aislada ni veredicto antimalware. |
| Privacidad de red/spyware y diagnóstico | Consultas al estado disponible en Android | Señales del sistema, no detección forense concluyente. |
| Anti prompt injection | Guardia de entrada y kill switch/honeytool | Cobertura basada en reglas; requiere revisión continua y límites fuera del LLM. |
| Evidencia e informes | Ledger local con SHA‑256, comparación de drift y exportación PDF/JSON | El digest no hace inmutable SharedPreferences ni conserva el artefacto original. |
| Alcance remoto | Allowlist de dominios en Bot Studio | Antes del cambio, lista vacía significaba permitir todo; texto sin host también pasa. |
| Estado de error ReAct | Clasificación compartida de errores locales | Salidas de captura, diagnóstico LAN, PCAP y herramientas locales producen un estado fallido cuando el adaptador informa error. |

La Skill `skill_security` ya declara las herramientas implementadas; los dos
presets auditores la incluyen, los perfiles guardados se migran una sola vez y
los bots personalizados pueden habilitarla o quitarla desde Studio. ReAct recibe
ejemplos de las capacidades realmente autorizadas. El
dispatcher central ejecuta prefijos locales antes del LLM en los canales que lo
usan, registra resultados no sensibles y conserva el alcance como requisito.
Estas herramientas son locales de Nano Mobile; no son conectores MCP remotos.

## Cambio aplicado en esta auditoría

1. Un objetivo URL/dominio/IP detectado queda bloqueado si el allowlist está
   vacío y requiere que el dueño registre el alcance desde Bot Studio.
2. Se reconoce IPv4 explícita en comandos y solicitudes, además de URL/dominios.
3. El mismo control corre en `BotAgentDispatcher.dispatch`, así que cubre
   entradas desde Studio, terminal y otros consumidores del dispatcher; el
   control de ReAct y `runWithGovernance` queda como defensa adicional.
4. Las operaciones locales sin objetivo remoto (por ejemplo, inspección de un
   archivo propio o estado Wi‑Fi del dispositivo) siguen el flujo existente.
5. Las sondas LAN tipadas comparten el mismo backend con ReAct y comandos; los
   errores de captura, LAN y capability probe ya no se reportan como éxito.
6. Las contraseñas evaluadas y las claves generadas se excluyen del historial
   conversacional de Studio y del Ledger local.
7. El receptor de PCAPdroid conserva la cabecera y cada registro recibidos.
   Identifica capturas vacías, rechazos de Android y el recorte al alcanzar 64 MiB.
   [Formato del exportador UDP](https://emanuele-f.github.io/PCAPdroid/dump_modes.html)
8. Una consulta OSV envía el ecosistema, nombre del paquete y versión. Un fallo
   de red o de formato se muestra como error. Las consultas completadas se
   registran en el historial de evidencias sin nota de seguridad.
   [Contrato de la API OSV](https://google.github.io/osv.dev/post-v1-query/)
9. El control de alcance evalúa los hosts explícitos reconocidos. Los selectores
   de PCAP, APK y carpetas comprueban por separado el permiso de lectura local.
   El canal remoto no puede iniciar estas lecturas ni las herramientas ReAct de
   seguridad del teléfono.

La detección de objetivo es una barrera de alcance por texto, no autorización
legal ni una frontera de red. Operaciones con destinos implícitos o formatos no
reconocidos aún necesitan validación específica en cada adaptador.

## Plan por fases

### Fase 1 · Cerrar gobernanza de Studio Bot

- Mantener el Scope con denegación por defecto para destino remoto.
- Requerir destino explícito y consentimiento antes de pruebas activas; validar
  URL, host, IP, puerto y red CIDR con tipos, no solo expresiones regulares.
- Unificar el resultado tipado de todas las herramientas locales; cubrir errores,
  permisos denegados, timeouts y capacidades nativas ausentes sin inferirlos del texto.
- Encapsular las capacidades de auditor en tools tipadas y allowlist; no exponer
  shell genérico a tareas de auditoría cuando haya equivalente especializado.
- Mostrar en cada resultado alcance efectivo, herramienta, tiempo y si fue
  observación pasiva o petición activa.

### Fase 2 · Integridad de evidencia y privacidad

- Guardar artefactos locales originales o referencias verificables con tamaño,
  fecha, origen y SHA‑256; separar el hash del resumen presentado.
- Añadir cadena de hashes o almacenamiento append‑only y exportación JSON
  reproducible. Minimizar datos sensibles y redactar antes de consultar IA externa.
- Tratar PCAP, APK, HTML y texto recuperado como datos no confiables; nunca
  ejecutar instrucciones encontradas en la evidencia.

### Fase 3 · Conectores reales y capacidades declaradas

- Definir contratos y salud/versiones de conectores antes de anunciar capacidad.
- Ampliar OSV al inventario de dependencias. Integrar MobSF/Androguard para APK, Semgrep/Gitleaks
  para repositorios, y Zeek/Suricata para PCAP mediante backend aislado.
- Mantener las claves y el procesamiento en backend/local; límites de tamaño,
  tiempo, memoria, concurrencia y cancelación en cada trabajo.
- Mostrar `disponible / degradado / no instalado`; nunca generar findings como si
  un conector ausente hubiese ejecutado un análisis.

### Fase 4 · CyberRange aislado

- Ofrecer Juice Shop/WebGoat solo en entorno explícitamente local, loopback y
  red interna; comprobar el aislamiento y fijar imágenes por digest.
- Ejecutar reproducciones PCAP y pruebas de detección con fixtures versionados.
- No dirigir pruebas activas a objetivos fuera del laboratorio registrado.

### Fase 5 · Correlación, operación y distribución

- Normalizar hallazgos (CWE/CVE, severidad, evidencia, confianza, mitigación) y
  correlacionar fuentes con timestamps, provenance y deduplicación.
- Desacoplar backend Linux/escritorio de Android; en APK conservar captura y
  análisis móvil de bajo consumo y delegar cargas pesadas a un servicio opt‑in.
- Publicar matriz de compatibilidad y políticas de retención, permisos y red.

## Criterios de salida

- Un objetivo remoto sin Scope registrado falla cerrado en todos los puntos de
  entrada del bot; destinos ambiguos no inician ejecución.
- Cada finding contiene evidencia reproducible, herramienta/version, alcance,
  hora y limitaciones; la ausencia de conector se representa explícitamente.
- PCAP/APK fuera de límites, redirecciones a destinos no permitidos y pruebas
  activas sin consentimiento son rechazadas antes de iniciar el trabajo.
- Revisión estática por cambio; pruebas automatizadas/dispositivo solo cuando
  se autorice expresamente según el acuerdo del proyecto.

## Pendiente de este turno

Quedan pendientes los conectores para Zeek, Suricata y MobSF, el laboratorio
Docker, el servidor MCP de análisis y la lectura automática de dependencias.
OSV funciona mediante el contrato de su API pública. La validación en el
teléfono requiere una compilación y una ejecución autorizadas.
