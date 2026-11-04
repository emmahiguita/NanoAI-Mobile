---
name: nano-design-tokens-guard
description: "Revisa Material 3 Expressive y tokens Liquid Glass en Nano, evitando valores duplicados, efectos costosos, accesibilidad rota y cambios visuales innecesarios."
---

# Nano Design Tokens Guard

1. Localiza ThemeData/ColorScheme/Tokens actuales; antes de crear nuevos, identifica equivalentes.
2. Detecta constantes mágicas repetidas de radio, blur, tint, opacidad, spacing, elevación y movimiento en componentes intervenidos.
3. Centraliza valores solo si existen al menos dos consumidores reales o una necesidad de diseño estable. Evita superclases o gestores de tema innecesarios.
4. Distingue Material 3 Expressive soportado en versión actual de adaptaciones visuales propias.
5. Para glassmorphism, limitar superficies y BackdropFilter; no afirmar que Flutter emula material Liquid Glass nativo al 100%.
6. Comprueba foco, contraste, texto ampliado, TalkBack, recursos GPU, reduce motion, modo claro y oscuro.
7. Las comprobaciones estáticas no validan rendimiento GPU real ni ausencia de clipping visual: documenta pruebas pendientes.
