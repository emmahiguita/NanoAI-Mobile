---
name: nano-dock-insets
description: "Audita y corrige dock flotante, SafeArea, keyboard IME, padding, último ítem oculto, FAB, navegación inferior Flutter/Compose de Nano."
---

# Nano Dock & Insets — auditoría de precisión

1. Localiza `Scaffold`, body, scroll, dock, FAB y estado del teclado con búsqueda dirigida. Si los contratos abarcan archivos, usa índice estructural si disponible.
2. Mapea **quién consume** el espacio de barra de sistema, notch, teclado, `SafeArea` y `Scaffold` para impedir dobles paddings.
3. Distingue dock en `bottomNavigationBar` de dock en `Stack`/`Overlay` (sus reglas de reserva son distintas).
4. Identifica la geometría efectiva: altura, margen inferior, separación, safe area no consumida y altura del teclado.
5. Comprueba si el scroll tiene suficiente `padding` al final para que el último elemento esté totalmente visible; mantén límites táctiles accesibles.
6. Inspecciona estado de pestañas Inicio / Modelos / Terminal, back, FAB y clips/transformaciones.
7. Aplica la corrección mínima sin reescribir el router ni añadir tarjetas.
8. Ejecuta inspección de diff y análisis estático dirigido. Solo tras autorización, realiza verificación visual de último elemento, teclado y rotación.
9. Entrega evidencias de código y separa verificación estática de verificación visual pendiente.
