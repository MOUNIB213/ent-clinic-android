import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.ent.clinic"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.ent.clinic"
        minSdk = 24
        targetSdk = 35
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Known fix on this toolchain: Android Lint crashes during
    // lintVitalRelease, so release-build lint checks are disabled.
    lint {
        checkReleaseBuilds = false
    }

    buildTypes {
        release {
            // Keep the launcher activity's exact class name: the manifest
            // references com.ent.clinic.MainActivity by name, and R8 would
            // otherwise rename it (v1.0.0/v1.0.1 crashed on launch with
            // ClassNotFoundException for exactly this reason).
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
            // Release signing: when android/key.properties exists (written
            // by CI from the ANDROID_KEYSTORE_* secrets, or locally by the
            // developer), sign with that keystore; otherwise fall back to
            // the debug key so the build still succeeds (debug-signed).
            // key.properties is git-ignored (android/.gitignore) — the
            // keystore itself must never be committed.
            val keystorePropertiesFile = rootProject.file("key.properties")
            if (keystorePropertiesFile.exists()) {
                val keystoreProperties = Properties()
                keystoreProperties.load(
                    FileInputStream(keystorePropertiesFile),
                )
                signingConfigs.create("release") {
                    keyAlias = keystoreProperties["keyAlias"] as String
                    keyPassword = keystoreProperties["keyPassword"] as String
                    storeFile = file(keystoreProperties["storeFile"] as String)
                    storePassword =
                        keystoreProperties["storePassword"] as String
                }
                signingConfig = signingConfigs.getByName("release")
            } else {
                signingConfig = signingConfigs.getByName("debug")
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

// TODO (Firebase): when the real google-services.json for the Android app
// arrives, drop it in android/app/google-services.json, uncomment the
// plugin below, and switch lib/core/firebase/firebase_bootstrap.dart to
// Firebase.initializeApp() with no options (see README.md).
// plugins {
//     id("com.google.gms.google-services")
// }

flutter {
    source = "../.."
}
