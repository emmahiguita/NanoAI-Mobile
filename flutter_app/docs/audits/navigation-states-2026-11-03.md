# Auditoría estática de estados: barra, drawer y FAB

Alcance: propietario global `nano_nav_mode_provider.dart`, overlay universal,
frame del shell, dock autónomo, gestos, cierre del FAB y aperturas comerciales.
No se ejecutaron pruebas, benchmarks, compilación, instalación ni dispositivo.

## Defectos contrastados y corregidos

1. `openFabMenu` y `toggleFabMenu` podían conservar el drawer abierto.
   Ahora abrir el FAB normaliza modo barra y desactiva drawer/píldora.
   Restaurar desde píldora también elimina los estados transitorios.
2. Cerrar el drawer no retiraba el foco de su buscador. La conversión a barra
   retira ese foco cuando el drawer estaba abierto.
3. Atrás solo cerraba menús mediante el PopScope del shell. El overlay vive
   fuera de las rutas: `nano_navigation_back_handler.dart` registra un dispatcher
   hijo del router, cierra primero el menú y deja pasar Atrás con un modal encima.
   Libera tanto la prioridad como su callback en dispose.
4. Los menús podían persistir al navegar y el scrim del FAB bloquear una pantalla
   con teclado, aunque sus acciones estuvieran ocultas. El ciclo global limpia
   menús al cambiar el path, descarta FAB con teclado/modal y difiere escrituras
   a post-frame. Los scrims también comprueban teclado y modal.
5. El gesto del shell limitaba dy a 0..50, perdiendo signo y magnitud. Una diagonal
   vertical podía superar artificialmente el umbral horizontal. Se acumulan
   ambos ejes completos y se reinicia la medición al iniciar/cancelar el gesto.
6. Tienda/Biblioteca cerraban el FAB antes de esperar datos: si su animación
   terminaba primero, mounted era falso y la ventana no abría. El drawer además
   buscaba Navigator desde un overlay hermano del router, sin ese ancestro.
   `nano_library_navigation.dart` espera datos antes de cerrar, obtiene el overlay
   del Navigator raíz, descarta propietarios desmontados y evita dobles aperturas.
7. Las rutas del FAB usaban context.push y la promoción larga usaba el contexto
   del overlay global. Ahora usan el router canónico y un contexto del Navigator.
   El mensaje de estado del búho usa un ScaffoldMessenger capturado antes del cierre.
8. Linux y Base de datos pertenecen a la rama Terminal, pero la selección global
   los identificaba como Inicio. El resolver refleja ahora la rama real.
9. El FAB seguía aceptando pulsaciones mientras se cerraba. Su cierre es idempotente
   y bloquea interacción durante la animación de salida; respeta movimiento reducido.

## Matriz de revisión por lectura

| Transición | Contrato del código final |
| --- | --- |
| Barra → drawer | Retira foco, cierra FAB y fija lado del panel |
| Drawer → barra | Cierra drawer/FAB y retira foco del buscador |
| Drawer → FAB | Estado canónico de barra, sin drawer simultáneo |
| FAB → cierre | Sin nuevas pulsaciones durante salida |
| Cambio de path | Limpia menús transitorios fuera del build |
| Teclado sobre FAB | Retira scrim y limpia FAB |
| Teclado en buscador drawer | Conserva drawer y permite filtrar |
| Modal superior | Navegación oculta; Atrás se delega al router |
| Atrás sin modal y con menú | Cierra menú antes de salir de la pantalla |
| Carga comercial tardía | No abre si el propietario desapareció |
| Arrastre diagonal/cancelado | Conserva ejes y no arrastra acumulación anterior |
| Minimización global | Sigue desactivada explícitamente; no se habilitó otra conducta |

La matriz documenta condiciones del código, no interacciones observadas.
La píldora global no es un estado alcanzable desde minimizeToPill: este método
restaura la barra por compatibilidad deliberada del producto. El frame conserva
sus estados de escritura sin activar un temporizador de colapso.

## Validación y límites

Análisis estático de toda `lib/core/widgets/navigation`: **No issues found!**
(salida 0). Fuentes modificadas por debajo de 200 líneas.
Pendientes: validación real de Atrás/predictive back, teclado, gestos, cambios
rápidos de ruta, rotación y carga lenta en dispositivo. No se certifica ausencia
de bugs ni cobertura total. No hubo revisión independiente en esta pasada.

Se lanzó `graphify update .`: terminó la extracción AST de 183 archivos; la
regeneración final del grafo seguía en curso al entregar esta auditoría.
