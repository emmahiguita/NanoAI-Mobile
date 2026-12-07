# nanocore-kmp

Código del módulo **Kotlin Multiplatform** propuesto para Android e iOS. La app
Flutter comparte actualmente su lógica en Dart y usa canales nativos en Kotlin
para Android y Swift para iOS.

## Arquitectura

```
nanocore-kmp/
└── src/
    ├── commonMain/        ← Lógica pura (100 % Kotlin stdlib + coroutines)
    │   ├── agent/
    │   │   ├── AgentLedger.kt          Memoria operativa podada (port de NanoTranscriptLedger.dart)
    │   │   ├── SensitiveDataPolicy.kt  Detección y redacción de datos sensibles
    │   │   └── TargetMatchPolicy.kt    Política de coincidencia de nodos UI
    │   ├── inference/
    │   │   ├── ThermalPolicy.kt        Throttling térmico normalizado
    │   │   ├── ModelGate.kt            Barrera de propiedad del motor (port de LocalModelGate.kt)
    │   │   └── InferenceEngine.kt      `expect class` del motor local
    │   └── messaging/
    │       ├── MessageClassifier.kt    Clasificador de notificaciones (port de WhatsAppClassifier.kt)
    │       ├── ReplyIdempotencyGuard.kt Guard at-most-once (port de ReplyAttemptLedger.kt)
    │       └── PlatformUrlOpener.kt    `expect object` para abrir URLs
    │
    ├── androidMain/       ← `actual` que envuelven el código Android existente
    │   ├── inference/
    │   │   ├── PlatformThermalProvider.kt  → PowerManager
    │   │   └── InferenceEngine.kt          → LiteRtEngineOwner / MNN JNI
    │   └── messaging/
    │       ├── PlatformHashProvider.kt     → MessageDigest SHA-256
    │       ├── NotificationBridge.kt       → StatusBarNotification → MessageEvidence
    │       └── PlatformUrlOpener.kt        → Intent.ACTION_VIEW
    │
    ├── iosMain/           ← `actual` sujetos al sandbox de iOS
    │   ├── inference/
    │   │   ├── PlatformThermalProvider.kt  → NSProcessInfo.thermalState
    │   │   └── InferenceEngine.kt          → contrato para llama.cpp, pendiente del bridge nativo
    │   └── messaging/
    │       ├── PlatformHashProvider.kt     → CommonCrypto CC_SHA256
    │       ├── IosNotificationBridge.kt    → UNNotification + WhatsApp URL Scheme
    │       └── (PlatformUrlOpener actual en IosNotificationBridge.kt)
    │
    ├── commonTest/        ← Tests unitarios sin emulador (todas las plataformas)
    │   └── NanoCoreTests.kt
    │
    └── nativeInterop/
        └── cinterop/
            └── llama.def  ← Descriptor cinterop para llama.cpp + Metal
```

## Lo que comparte vs lo que difiere

| Componente | commonMain | androidMain | iosMain |
|---|---|---|---|
| `ThermalPolicy` (reglas) | ✅ | — | — |
| `PlatformThermalProvider` | `expect` | `PowerManager` | `NSProcessInfo` |
| `ModelGate` (mutex) | ✅ | — | — |
| `InferenceEngine` (contrato) | `expect` | Adaptador Android | Bridge llama.cpp pendiente |
| `AgentLedger` | ✅ | — | — |
| `SensitiveDataPolicy` | ✅ | — | — |
| `TargetMatchPolicy` | ✅ | — | — |
| `MessageClassifier` (reglas) | ✅ | — | — |
| Fuente de notificaciones | — | `NotificationListenerService` | Adaptador para notificaciones propias de Nano |
| Acción de respuesta | — | `RemoteInput` | Apertura de WhatsApp con confirmación manual |

## Integración con Flutter

El proyecto Android todavía no incluye `nanocore-kmp` y el target Runner de
Xcode no enlaza `NanoCoreKMP.framework`. Los contratos activos son los canales
existentes de `flutter_app`:

```
Flutter (Dart) ← MethodChannel → Android Kotlin / iOS Swift
```

## Requisitos para integrar KMP

1. Definir un proyecto Gradle y un catálogo para resolver las referencias `libs`
   del módulo.
2. Compilar y validar el framework Kotlin/Native en macOS para dispositivos y
   simuladores, y conectar los símbolos reales de llama.cpp a
   `NativeLlamaBridge` antes de publicar el motor.
3. Elegir una primera política compartida que ya tenga consumidores en ambas
   plataformas y conectarla a sus canales sin duplicar las reglas de Dart.
4. Para compartir contenido con Nano desde otras apps, crear y firmar una
   extensión de compartir con su propio target. El adaptador de notificaciones
   recibe evidencia de Nano y no puede leer notificaciones privadas de otras apps.
