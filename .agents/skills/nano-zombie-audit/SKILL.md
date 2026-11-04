---
name: nano-zombie-audit
description: "Encuentra duplicados y candidatos a componentes zombis en Flutter/Kotlin con codebase-memory-mcp, búsqueda híbrida, seguridad ante llamadas dinámicas."
---

# Nano Zombie Audit — grafo + confirmación

1. Delimita el módulo: no intentes clasificar todo el repositorio al mismo tiempo.
2. Comprueba disponibilidad de Codebase Memory; si existe, verifica `check_index_coverage` y estado de indexado. Si no, usa `rg` y referencias del IDE.
3. Encuentra símbolos relevantes (`search_graph` o equivalentes); consulta `trace_path(direction="inbound")` y amplía a `CALL_REFERENCE` cuando esté soportado.
4. Para candidatos sin inbound, revisa rutas, factories, callbacks, DI, `MethodChannel`, `EventChannel`, AndroidManifest, código generado, strings, assets y tests.
5. Documenta cada uno con: ruta, símbolo, inbound, referencias alternas, hipótesis de uso, nivel de confianza y estado ACTIVO / DUPLICADO / ZOMBI CONFIRMADO / SOSPECHOSO / PROTEGIDO.
6. Clasifica ZOMBI CONFIRMADO solo si se han descartado consumidores relevantes, sin asumir que el grafo es perfecto.
7. No elimines nada en modo auditoría. Entrega candidatos y una propuesta de migración para duplicados; solicitar acción concreta posterior.
8. Evita consultas de grafo sin límite; presenta un máximo de 20 candidatos por ciclo.
