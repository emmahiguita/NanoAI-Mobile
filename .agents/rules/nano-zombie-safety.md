---
trigger: model_decision
description: "Auditoría segura de componentes zombis, duplicados, rutas huérfanas, canales Flutter-Kotlin o limpieza de arquitectura en Nano."
---

# Seguridad de detección de código huérfano

Clasificar ACTIVO, DUPLICADO, ZOMBI CONFIRMADO, SOSPECHOSO o PROTEGIDO.

- `trace_path(direction="inbound")` es evidencia parcial de llamadas, no prueba de ausencia de consumidores.
- Comprobar cobertura del índice y `CALL_REFERENCE`, rutas dinámicas, factories, registradores, tests, activos y reflexión.
- Buscar uso como valor/callback, constructores, literales de rutas, `MethodChannel`, `EventChannel`, servicios y Android Manifest.
- No borrar SOSPECHOSOS ni PROTEGIDOS.
- Antes de borrar un duplicado, escoger implementación canónica, migrar consumidores, comparar contratos y registrar reversibilidad.
- Nunca equiparar ausencia de referencias léxicas con ausencia de uso en ejecución.
