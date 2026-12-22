plugins {
    id("com.android.application")
    // El plugin de Flutter va después del de Android.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "io.github.harchi18.hemeroteca"
    // flutter_local_notifications pide 37 como mínimo.
    compileSdk = maxOf(37, flutter.compileSdkVersion)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "io.github.harchi18.hemeroteca"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        // Clave de pruebas compartida, como en cualquier proyecto Android: no es
        // secreta. Está en el repositorio para que todos los APK lleven la misma
        // firma y se puedan actualizar sin perder la colección. Para publicar en
        // Google Play haría falta otra, privada.
        getByName("debug") {
            storeFile = file("pruebas.keystore")
            storePassword = "android"
            keyAlias = "androiddebugkey"
            keyPassword = "android"
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}
