buildscript {
    repositories {
        google()
        mavenCentral()
        // Repositorio oficial de lanzamientos standalone de R8/D8 de Google.
        maven { url = uri("https://storage.googleapis.com/r8-releases/raw") }
    }
    dependencies {
        // AGP 8.11.1 incluye R8 8.11.18, que no soporta metadatos de Kotlin 2.4.0
        // (requerido por LiteRT 0.17.1). Matriz oficial Android: Kotlin 2.4 -> R8 >= 9.1.29.
        classpath("com.android.tools:r8:9.1.29")
    }
}

allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)

    // Compila plugins nativos (ej. :jni) para arm64-v8a + armeabi-v7a (omitiendo x86/x86_64),
    // y eleva el piso de minSdk a 24 en librerías heredadas (ej. :file_picker con minSdk 21)
    // para evitar conflictos de Manifest Merger con :flutter_plugin_android_lifecycle (minSdk 24).
    if (project.name != "app") {
        pluginManager.withPlugin("com.android.library") {
            extensions.configure<com.android.build.api.dsl.LibraryExtension> {
                defaultConfig {
                    ndk {
                        abiFilters.clear()
                        abiFilters.addAll(listOf("arm64-v8a", "armeabi-v7a"))
                    }
                }
                lint {
                    checkReleaseBuilds = false
                    abortOnError = false
                }
            }
            // AGP 8.11.1 usa Kotlin 2.2.0 embebido en Lint Vital; los plugins externos compilados
            // contra kotlin-stdlib 2.4.0 (por LiteRT) fallan en lintVitalAnalyzeRelease.
            tasks.configureEach {
                if (name.startsWith("lintVital")) {
                    enabled = false
                }
            }
            extensions.configure<com.android.build.api.variant.LibraryAndroidComponentsExtension> {
                finalizeDsl { ext ->
                    if ((ext.defaultConfig.minSdk ?: 0) < 24) {
                        ext.defaultConfig.minSdk = 24
                    }
                }
            }
        }
    }
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
