import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

// The upload key's location and passwords, from android/key.properties - a file kept out of
// git (see the root .gitignore) because it holds the passwords. The keystore itself lives
// outside the repository altogether.
//
// Absent on a fresh clone and in CI, and that is fine: release builds then fall back to the
// debug key, so the project still compiles everywhere. Such a build cannot be uploaded to the
// Play Store - Google rejects a debug-signed bundle - which is the right failure: loud, and
// at the upload, never a silently mis-signed release.
val keyProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}
val hasUploadKey = keyProperties.getProperty("storeFile") != null

android {
    namespace = "ma.marketfood.app"
    // 37, not Flutter's own default of 36: flutter_local_notifications and the workmanager
    // plugins are published against it and the build refuses them otherwise. compileSdk only
    // says which APIs may be referenced at build time - what the app asks of the phone it is
    // installed on is targetSdk, below, which is untouched.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // flutter_local_notifications is written against java.time, which Android only has
        // from API 26. Desugaring rewrites those calls so the app still runs on the older
        // phones a wholesale customer is likely to be carrying.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // The same identifier as the iOS bundle: one app, reserved under one name on both
        // stores. It can never change once published.
        applicationId = "ma.marketfood.app"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Both come from `version:` in pubspec.yaml (1.0.0+1 = name 1.0.0, code 1). The code
        // must go up with every upload; the Play Store refuses a number it has already seen.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasUploadKey) {
            create("release") {
                storeFile = file(keyProperties.getProperty("storeFile"))
                storePassword = keyProperties.getProperty("storePassword")
                keyAlias = keyProperties.getProperty("keyAlias")
                keyPassword = keyProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (hasUploadKey) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

dependencies {
    // The backport the desugaring above rewrites against.
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}
