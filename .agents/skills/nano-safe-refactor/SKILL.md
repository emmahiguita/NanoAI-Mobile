---
name: nano-safe-refactor
description: "Refactoriza componentes duplicados y navegación de Nano con diff mínimo, contratos, Clean Architecture, SOLID y límite 199 líneas."
---

# Nano Safe Refactor

1. Antes de editar, revisa modificaciones sin confirmar y contratos de consumidores relevantes.
2. Establece criterios de aceptación concretos y un plan corto de extracción/cohesión.
3. Elige implementación canónica de código duplicado por estabilidad y contrato, no por longitud.
4. Cambia el número mínimo de archivos; preserva estado, persistencia, IME, navegación, APIs públicas y rutas dinámicas.
5. Documenta en español clases y funciones modificadas; no comprimas líneas; verifica `<=199` líneas físicas en cada fuente propia modificada.
6. Revisa diff y análisis estático focalizado; ejecutar tests solo si está autorizado.
7. Si ocurre fallo, analiza si es introducido o preexistente; no uses `git reset --hard` ni reviertas cambios ajenos.
8. Presenta los resultados como VERIFICADO / PARCIAL / NO VERIFICADO / BLOQUEADO y registra los riesgos.
