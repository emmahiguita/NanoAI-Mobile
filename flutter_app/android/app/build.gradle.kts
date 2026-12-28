import java.util.Properties
plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val nanoPackagingProps = Properties().apply {
    file("nano_packaging.properties").inputStream().use(::load)
}
fun packagingList(key: String): List<String> =
    nanoPackagingProps.getProperty(key, "").split(",").map(String::trim).filter(String::isNotEmpty)

android {
    namespace = "dev.nanoai.mobile"
    compileSdk = 36
    ndkVersion = "28.2.13676358"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    // A14.4: habilita la compilación de AIDL (UserService de Shizuku) y BuildConfig.
    buildFeatures {
        aidl = true
        buildConfig = true
    }

    defaultConfig {
        applicationId = "dev.nanoai.mobile"
        testInstrumentationRunner =
            "dev.nanoai.mobile.services.RemoteInputFixtureInstrumentation"
        // minSdk 26 = Android 8.0 (linker namespaces require API 24+;
        // 26 chosen for Treble/VNDK stability and >=95% device coverage).
        minSdk = 26
        // Play exige targetSdk 36 (Android 16) a partir de 31-ago-2026.
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // Solo recursos de idiomas usados en la app; recorta ~80 traducciones de AndroidX/Material/MLKit.
        resourceConfigurations += listOf("es", "en")

        ndk {
            // Lee target-platform desde `-P` o `local.properties` para evitar ~17 MB muertos de armeabi-v7a.
            val lp = Properties().apply { rootProject.file("local.properties").takeIf { it.exists() }?.inputStream()?.use(::load) }
            val tp = (project.findProperty("target-platform") as? String) ?: lp.getProperty("target-platform") ?: ""
            abiFilters.addAll(if (tp == "android-arm64") listOf("arm64-v8a") else listOf("arm64-v8a", "armeabi-v7a"))
        }
    }

    flavorDimensions += listOf("distribution")

    productFlavors {
        create("playStore") {
            dimension = "distribution"
            applicationId = "dev.nanoai.mobile"
            buildConfigField("boolean", "PLAY_STORE_BUILD", "true")
        }
        create("fullSideload") {
            dimension = "distribution"
            applicationId = "dev.nanoai.mobile"
            buildConfigField("boolean", "PLAY_STORE_BUILD", "false")
        }
          // Flutter desinstala la app de integración al terminar. Este paquete
          // separado impide que esa limpieza elimine los datos de Nano principal.
          create("personalValidation") {
              dimension = "distribution"
              applicationId = "dev.nanoai.mobile.validation"
              buildConfigField("boolean", "PLAY_STORE_BUILD", "false")
          }
    }

    externalNativeBuild {
        cmake {
            path = file("src/main/cpp/CMakeLists.txt")
            version = "3.22.1"
        }
    }

    signingConfigs {
        create("release") {
            enableV1Signing = true
            enableV2Signing = true
            enableV3Signing = true
            enableV4Signing = false

            val keystorePath = System.getenv("NANOAI_KEYSTORE")
            val allowDebugFallback = System.getenv("NANOAI_ALLOW_DEBUG_KEYSTORE_FOR_RELEASE") == "true"
            val keyPropsFile = rootProject.file("key.properties")
            val keyProps = Properties()
            if (keyPropsFile.exists()) {
                keyPropsFile.inputStream().use { keyProps.load(it) }
            }

            if (keystorePath != null && file(keystorePath).exists()) {
                storeFile = file(keystorePath)
                storePassword = System.getenv("NANOAI_KEYSTORE_PASS")
                keyAlias = System.getenv("NANOAI_KEY_ALIAS")
                keyPassword = System.getenv("NANOAI_KEY_PASS")
                println("NanoAI: release signing con keystore externo.")
            } else if (keyProps.containsKey("storeFile") && rootProject.file(keyProps.getProperty("storeFile")).exists()) {
                storeFile = rootProject.file(keyProps.getProperty("storeFile"))
                storePassword = keyProps.getProperty("storePassword")
                keyAlias = keyProps.getProperty("keyAlias")
                keyPassword = keyProps.getProperty("keyPassword")
                println("NanoAI: release signing con key.properties.")
            } else if (allowDebugFallback) {
                storeFile = signingConfigs.getByName("debug").storeFile
                storePassword = signingConfigs.getByName("debug").storePassword
                keyAlias = signingConfigs.getByName("debug").keyAlias
                keyPassword = signingConfigs.getByName("debug").keyPassword
                println("NanoAI: release signing con debug keystore (SOLO DESARROLLO)")
            } else {
                // Sin credenciales en código fuente: exige key.properties (gitignored),
                // variables NANOAI_KEYSTORE_* o opt-in explícito para desarrollo.
                println("NanoAI: sin keystore release configurado (usa key.properties o NANOAI_KEYSTORE).")
            }
        }
    }

    packaging {
        jniLibs {
            // El runtime abre .so por ruta: deben ir comprimidas y extraerse.
            useLegacyPackaging = true
            // Bibliotecas de terceros ya vienen stripped; omitir llvm-strip acelera el build.
            keepDebugSymbols += listOf("**/liblitertlm_jni.so", "**/libmlkit*.so", "**/libbarhopper_v3.so")
            excludes += packagingList("jniLibs")
            val tpProp = (project.findProperty("target-platform") as? String)?.trim().orEmpty()
            if (tpProp == "android-arm64") excludes += "lib/armeabi-v7a/**"
        }
        resources {
            excludes += packagingList("resources")
            pickFirsts += "assets/mlkit-google-ocr-models/**"
            pickFirsts += "assets/mlkit_label_default_model/**"
        }
    }

    buildTypes {
        configureEach {
            // Respeta `target-platform=android-arm64` (ahorra ~17 MB); en universal mantiene 32+64 bits.
            val lp = Properties().apply { rootProject.file("local.properties").takeIf { it.exists() }?.inputStream()?.use(::load) }
            val tp = (project.findProperty("target-platform") as? String) ?: lp.getProperty("target-platform") ?: ""
            ndk {
                abiFilters.clear()
                abiFilters.addAll(if (tp == "android-arm64") listOf("arm64-v8a") else listOf("arm64-v8a", "armeabi-v7a"))
            }
        }
        release {
            signingConfig = signingConfigs.getByName("release")
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }
}

flutter {
    source = "../.."
}

// API vigente de Kotlin 2.4; mantiene el mismo bytecode Java 17.
kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
    }
}

dependencies {
    // Proporciona el tema Material 3 de la pantalla nativa del búho.
    implementation("com.google.android.material:material:1.12.0")
    // Client Hints de WebView: sincroniza identidad desktop para WhatsApp Web.
    implementation("androidx.webkit:webkit:1.12.0")
    // Motor real, fijado a una versión reproducible de Google Maven.
    implementation("com.google.ai.edge.litertlm:litertlm-android:0.17.1")
    testImplementation("junit:junit:4.13.2")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-core:1.8.1")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.8.1")
    implementation("org.tukaani:xz:1.9")
    implementation("com.google.mlkit:text-recognition:16.0.1")
    implementation("com.google.mlkit:barcode-scanning:17.3.0")
    implementation("com.google.mlkit:image-labeling:17.0.8")
    implementation("com.google.android.gms:play-services-mlkit-document-scanner:16.0.0")
    // Extracción local de texto para convertir catálogos PDF en propuestas
    // revisables; el documento nunca modifica la tienda automáticamente.
    implementation("com.tom-roush:pdfbox-android:2.0.27.0")
    implementation("dev.rikka.shizuku:api:13.1.5")
    implementation("dev.rikka.shizuku:provider:13.1.5")
    // Nano Audio Core: Media3 (ExoPlayer + SimpleCache + DownloadManager + WorkManager).
    val media3 = "1.5.1"
    implementation("androidx.media3:media3-exoplayer:$media3")
    implementation("androidx.media3:media3-exoplayer-dash:$media3")
    implementation("androidx.media3:media3-exoplayer-hls:$media3")
    implementation("androidx.media3:media3-database:$media3")
    implementation("androidx.media3:media3-exoplayer-workmanager:$media3")
}

// Excluye WebAssembly solo-Web de sherpa_onnx (-4.25 MB) y el duplicado assets/bin/cactus (-0.71 MB; se usa libcactus.so).
tasks.matching { it.name.startsWith("copyFlutterAssets") }.configureEach {
    doLast {
        outputs.files.forEach {
            file("$it/flutter_assets/packages/sherpa_onnx_web").deleteRecursively()
            file("$it/flutter_assets/assets/bin/cactus").delete()
        }
    }
}
