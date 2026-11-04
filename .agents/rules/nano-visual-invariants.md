---
trigger: model_decision
description: "Invariantes visuales de Nano cuando se modifican dock, FAB, Scaffold, SafeArea, layouts, navegación, Material 3 Expressive o Liquid Glass."
---

# Nano Visual Invariants

- Conservar **Inicio / Modelos / Terminal** como destinos principales; FAB independiente.
- La cápsula de cristal flotante no debe ocultar ni bloquear el último elemento interactivo del contenido desplazable.
- Calcular espacio reservado desde la **geometría real** de dock, gap e insets todavía no consumidos; nunca sumar insets dos veces.
- Verificar `SafeArea`, `MediaQuery`, `viewInsets` e `innerPadding` de Scaffold Flutter; en Compose, `WindowInsets`, `imePadding` y consumo real.
- Una barra de búsqueda visible por ámbito. No duplicar propietarios del router ni estado de pestañas.
- Mantener tokens de vidrio, contrastes, selección, espaciado y movimiento centralizados; no crear un contenedor traslúcido por cada widget.
- Evitar pantallas negras, clipping de información relevante, contenido debajo del teclado, jank, distorsiones y alturas rígidas.
- Análisis estático evidencia propiedades del código; **prueba visual de visibilidad requiere dispositivo o pruebas UI autorizadas**.
