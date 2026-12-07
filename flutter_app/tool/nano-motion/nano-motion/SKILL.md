---
name: nano-motion
description: Selecciona y aplica transiciones y microinteracciones en la UI de Nano Mobile. Úsala al pedir movimiento visual en controles, rutas, dock o contenido, o al comparar recetas Flutter, SwiftUI y Compose.
---

# Movimiento en Nano Mobile

Consulta el catálogo desde el MCP `nano-motion`. Si el servidor no está registrado, usa `python -B flutter_app/tool/nano-motion/motion_cli.py` con los mismos argumentos. El selector y las fuentes se explican en [la guía](../README.md).

1. Ubica el componente real y sus dueños de estado, foco y ruta. Prefiere el grafo del repositorio y los tokens o widgets Nano que ese componente ya usa.
2. Pide `plan_effect` con el tipo de componente y su plataforma. Una elección explícita del usuario se pasa como `mode=manual` y `effect_id`. Para una comparación usa `mode=manual` sin efecto. Si pidió implementar y delegó la decisión, usa `mode=auto` y la opción apta del catálogo.
3. Si el resultado es `ready` y se pidió editar, aplica la receta solo al componente solicitado. Conserva el dueño del foco y la ruta. Si es `review` o `measure`, comprueba primero los requisitos de la receta. Respeta la autorización existente para dependencias, recursos y mediciones. Usa una solución estática si corresponde.
4. Solicita `get_effect` solo para la receta elegida. En Flutter reutiliza `NanoMotionDurations`, `NanoMotionCurves`, `NanoPressResponse`, `GlassSurface` o `nanoHeroZoomRoute` cuando ya encajen. Mantén las APIs nativas en su módulo.
5. Implementa la alternativa sin interpolación con `MediaQuery.disableAnimationsOf(context)` en Flutter o el equivalente de plataforma. Pausa animaciones decorativas fuera de pantalla. En dock y formularios, conserva geometría, texto y foco al abrir el IME.
6. Revisa el cambio y ejecuta el análisis estático aplicable. Compila, mide o interactúa con un dispositivo en el alcance autorizado del encargo. Distingue lo que se verificó y el efecto elegido.

Una solicitud de investigar, listar o comparar entrega opciones y sus fuentes. La selección automática se usa dentro de una solicitud de implementación. El servidor solo consulta el catálogo.
