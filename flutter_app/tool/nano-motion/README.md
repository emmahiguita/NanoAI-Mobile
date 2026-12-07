# Catálogo de movimiento para Nano Mobile

Abre [el selector](selector.html), elige plataforma y componente y copia la solicitud a Codex. **Elegir del catálogo** presenta las alternativas. **Propuesta automática** selecciona una técnica apta para el componente. Agrega la pantalla o el archivo para delimitar dónde se aplicará.

El flujo automático se activa desde `AGENTS.md` cuando pides implementar movimiento y delegas la decisión. La skill inspecciona el componente real y modifica el código de esa solicitud. Las tres herramientas MCP devuelven recetas de solo lectura. Los efectos con assets o coste gráfico requieren revisar sus condiciones antes de integrarlos.

## Qué aplicar en Nano

| Componente | Primera opción | Alternativa para revisar |
|---|---|---|
| Botón | `press-scale` sobre el control que ya maneja la acción | `morph-action` o `rive-machine` si cambia el estado real |
| Ruta | `route-fade` con el router y la transición Nano existentes | `shared-element` cuando el origen y destino representan el mismo elemento |
| Formulario | `field-focus` que cambia borde y etiqueta | Aparición escalonada en contenido auxiliar cuando el alcance lo pide |
| Modal | `interactive-sheet` sobre el modal que ya gestiona el gesto y los insets | `shared-element` para abrir un detalle desde una tarjeta |
| Dock | `tab-indicator` limitado a la píldora de selección | Transición del editor solo si conserva su conexión IME y su foco |
| Cristal | `glass-surface` con Liquid Glass de Nano | `fragment-shader` en una región medida |
| Carga | `progress-state` con indicador o estado estático accesible | `shimmer` acotado o `lottie-feedback` con un recurso aprobado |
| Listas | `list-state` dentro de la fila que cambia | `list-gesture` si reordenar o deslizar ya forma parte del flujo |
| Iconos | `icon-state` con el control y la etiqueta existentes | `rive-machine` o `lottie-feedback` cuando aporte información |
| Scroll | `scroll-progress` sobre la posición del scroll existente | `parallax` en una sola cabecera con fallback estático |

El catálogo incluye código Dart de ejemplo para [respuesta al pulsar](examples/press_scale.dart), [cambio de icono](examples/state_fade.dart) e [indicador de pestaña](examples/tab_indicator.dart). Usan los tokens Nano. En producción reutiliza el componente existente cuando ya resuelve el patrón.

## Investigación de los recursos del texto adjunto

Consulta realizada el 15 de noviembre de 2026. Las fuentes de implementación pertenecen al mantenedor del paquete, a su repositorio o a la documentación oficial de su plataforma.

### Galerías y activos

| Recurso | Qué aporta y cómo usarlo |
|---|---|
| FlutterFX | Demos de efectos Flutter con acceso al código. Úsalo para estudiar reveal, partículas, hover y blur. Revisa el origen de cada ejemplo antes de portar código o assets. [Playground de FlutterFX](https://www.flutterfx.com/) |
| Rive Marketplace | Descubrimiento de ilustraciones y controles con animación vectorial. Para controles interactivos conviene revisar la máquina de estados, el archivo y sus términos. [Marketplace](https://rive.app/marketplace/) |
| LottieFiles | Ilustraciones animadas para confirmación, error, carga o estado vacío. Comprueba las condiciones del archivo. La licencia pública contempla redistribución y versiones derivadas bajo sus términos. [Catálogo](https://lottiefiles.com/) · [Licencia pública](https://lottiefiles.com/page/license) |
| Mobbin | Referencias de navegación, formularios y flujos reales. Sirve para comprobar la secuencia de estados, la jerarquía y el patrón de interacción. [Mobbin](https://mobbin.com/) |
| Flutter Animations Gallery | Ejemplos de APIs nativas de Flutter con demo navegable y repositorio MIT. Útil para experimentar con curvas y widgets antes de elegir una dependencia. [Repositorio y demo](https://github.com/bizz84/flutter_animations_gallery) |
| Flutter Gems | Índice para descubrir librerías por familia. La documentación del paquete es la referencia para evaluar licencia, dependencias y compatibilidad. [Directorio de movimiento](https://fluttergems.dev/animation-transition/) |

### Flutter

| Recurso | Cuándo considerarlo |
|---|---|
| Flutter Animation Cookbook | Base para rutas, opacidad, interpolación y movimiento. Permite resolver varios efectos con widgets del SDK. [Cookbook](https://docs.flutter.dev/cookbook/animation) |
| `flutter_animate` | Secuencias declarativas de entrada, color, desplazamiento, escala y brillo. Encaja si una composición de efectos justifica añadir el paquete. [Paquete y ejemplos](https://pub.dev/packages/flutter_animate) |
| `animations` | Material Motion con Container Transform, Shared Axis, Fade Through y Fade. Útil para flujos de navegación con una relación visual clara. [Paquete de Flutter](https://pub.dev/packages/animations) |
| `rive` | Animación interactiva controlada por estado, con runtime para archivos `.riv`. Evalúa el renderer en las plataformas que usa la app. [Runtime Flutter](https://pub.dev/packages/rive) |
| `lottie` | Reproducción de animaciones Lottie en Flutter. Útil para estados visuales puntuales con un recurso local y una alternativa estática. [Reproductor Flutter](https://pub.dev/packages/lottie) |
| `flutter_shaders_ui` | Widgets GLSL para cristal, brillo, shimmer y auroras. Conviene medir un área pequeña en perfil antes de ampliarlo. [Paquete](https://pub.dev/packages/flutter_shaders_ui) · [Shaders en Flutter](https://docs.flutter.dev/ui/design/graphics/fragment-shaders) |

### iOS nativo

| Recurso | Cuándo considerarlo |
|---|---|
| Apple Liquid Glass | Referencia de material, legibilidad y profundidad. Usa la implementación nativa en módulos con disponibilidad apropiada. La contraparte Flutter de Nano es `GlassSurface`. [Liquid Glass](https://developer.apple.com/documentation/TechnologyOverviews/liquid-glass) |
| Open SwiftUI Animations | Ejemplos visuales para estudiar entrada, salida, carga y resortes. Úsalos como referencia para adaptar el comportamiento a cada framework. [Repositorio](https://github.com/amosgyamfi/open-swiftui-animations) |
| SwiftUI Animations Gallery | Demostraciones de componentes SwiftUI y efectos gráficos. El repositorio indica Apache-2.0. Revisa la API y disponibilidad del ejemplo que elijas. [Repositorio](https://github.com/Shubham0812/SwiftUI-Animations) |
| PhaseAnimator y KeyframeAnimator | `PhaseAnimator` para estados discretos. `KeyframeAnimator` para secuencias con valores interpolados en el tiempo. [Ejemplos oficiales](https://developer.apple.com/documentation/swiftui/controlling-the-timing-and-movements-of-your-animations) |
| SF Symbols Effects | Movimiento de iconos en módulos Apple. Conserva un estado visual estático para Reducir movimiento. [Documentación de Symbols](https://developer.apple.com/documentation/symbols) |
| Apple HIG Motion | Criterios para usar el movimiento como señal de orientación, estado o interacción. Aplicables como principios de diseño en Flutter. [HIG Motion](https://developer.apple.com/design/human-interface-guidelines/motion) |

### Android nativo

| Recurso | Cuándo considerarlo |
|---|---|
| Jetpack Compose Animation | APIs de Kotlin para animar valores, visibilidad y cambios de contenido en módulos Compose. [Animaciones en Compose](https://developer.android.com/develop/ui/compose/animation/introduction) |
| Shared Element Transitions | `SharedTransitionLayout` y elementos emparejados por identidad visual. En Flutter el patrón equivalente parte de `Hero`. [Compose](https://developer.android.com/develop/ui/compose/animation/shared-elements) · [Flutter Hero](https://docs.flutter.dev/ui/animations/hero-animations) |

## Ejecutar y conectar

Desde la raíz de Nano Mobile, con Python 3.11 o posterior:

```powershell
python -B flutter_app/tool/nano-motion/motion_cli.py list --component dock
python -B flutter_app/tool/nano-motion/motion_cli.py plan dock
python -B flutter_app/tool/nano-motion/motion_cli.py plan loading --mode manual
python -B flutter_app/tool/nano-motion/motion_cli.py plan route --mode manual --effect-id shared-element --reduced-motion
python -B flutter_app/tool/nano-motion/motion_cli.py get press-scale
python -B flutter_app/tool/nano-motion/motion_cli.py html
```

- La [skill](nano-motion/SKILL.md) es el flujo de trabajo de Codex. Está vinculada desde la guía del repositorio. Puedes pedir «Aplica automáticamente un efecto al indicador de Inicio» o elegir un ID del selector.
- El [servidor MCP](motion_mcp.py) expone `list_effects`, `plan_effect` y `get_effect`. Copia la [configuración de ejemplo](config.example.toml) a `config.toml` y recarga Codex. Usa Python 3.11 o posterior con `mcp>=1.28,<2`. En otra máquina también puedes usar `uv` como comando y `["run", "--script", "RUTA_ABSOLUTA/motion_mcp.py"]` como argumentos. [Configuración MCP de Codex](https://developers.openai.com/codex/mcp) · [SDK de Python v1](https://py.sdk.modelcontextprotocol.io/v1/)
- La CLI y el HTML se pueden usar sin registrar el MCP. Regenera el HTML cada vez que cambies las definiciones de `catalog/`.

La verificación de una futura aplicación debe cubrir estado final, foco y Reducir movimiento. Para GPU y scroll de alta frecuencia, mide en perfil en el dispositivo objetivo cuando esa prueba forme parte del encargo.
