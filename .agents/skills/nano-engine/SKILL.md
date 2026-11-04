---
name: nano-engine
description: "Orquestador inteligente para Nano Mobile. Procesa prompts extensos o complejos, clasifica la tarea (FAST/STANDARD/DEEP) y activa bajo demanda únicamente las skills y MCPs especializados necesarios sin saturar el contexto."
---

# Nano Engine — Orquestador de Prompts y Skills

Cuando el usuario envíe un prompt extenso, complejo o una especificación maestra, **nano-engine** descompone la solicitud y enruta la ejecución a las skills especializadas correspondientes, evitando cargar instrucciones irrelevantes en el contexto.

## 1. Clasificación de Alcance (Modo de Ejecución)
- **FAST (Cambio localizado)**: 1 archivo, bug visual puntual o ajuste cosmético.
  -> Inspección léxica rápida (ripgrep / codespelunker) -> Cambio mínimo -> Verificación de líneas.
- **STANDARD (Varios componentes)**: Ajustes en navegación, flujo de datos o integración Flutter-Kotlin.
  -> Grafo de dependencias (codebase-memory-mcp) -> Plan corto -> Refactor seguro.
- **DEEP (Arquitectura / Auditoría profunda)**: Cambios transversales, auditoría de zombis o rediseño de dock.
  -> Ejecución por Fases (Fase 1: Dock/Insets -> Fase 2: Zombis -> Fase 3: Refactor).

## 2. Matriz de Enrutamiento de Skills
Según los términos e intención del prompt del usuario, activa en secuencia única:
| Intención Detectada | Skill a Activar | Herramientas / MCP |
| :--- | :--- | :--- |
| Dock, cápsula flotante, FAB, SafeArea, teclado, viewInsets, último ítem oculto | `/nano-dock-insets` | `ripgrep`, `dart-mcp-server` |
| Código huérfano, componentes zombi, métodos sin llamadas, rutas inactivas | `/nano-zombie-audit` | `codebase-memory-mcp` (search_graph, trace_path) |
| Refactorización, duplicados, consolidación, Clean Architecture, límite 199 líneas | `/nano-safe-refactor` | `dart-mcp-server` (analyze_files) |
| Liquid Glass, Material 3 Expressive, tokens, blur, radios, colores, contraste | `/nano-design-tokens-guard` | Inspección de ThemeData / Tokens |
| Auditoría empírica de UI o comportamiento móvil | `/nano-desktop-audit-loop` | Capturas / ADB / `artemis` |

## 3. Protocolo de Ejecución Cerrado
1. **Filtro de Contexto**: No vuelques el repositorio completo ni ejecutes múltiples MCPs simultáneos en frío.
2. **Diagnóstico Sustentado**: Identifica archivo y línea con evidencia comprobada. Si no hay certeza, clasifica como HIPÓTESIS.
3. **Invariantes Inviolables**:
   - Máximo 199 líneas físicas por archivo fuente propio creado o modificado.
   - Documentación en español explicativa (DartDoc / KDoc).
   - El dock inferior (Inicio, Modelos, Terminal + FAB) nunca debe tapar el último elemento desplazable.
4. **Entrega Outcome-First**:
   - 🎯 Resultado en una frase.
   - 🔍 Causa raíz comprobada.
   - 🛠️ Archivos modificados y conteo de líneas final (<= 199).
   - 🧪 Verificaciones estáticas realizadas.
   - ⚠️ Pruebas visuales y riesgos pendientes.
