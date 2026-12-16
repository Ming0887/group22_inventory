
import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

// ---------------------------------------------------------------------------
// Optional release signing configuration.
//
// `android/key.properties` is NOT committed to version control (see
// .gitignore). Copy `android/key.properties.example` to `android/key.properties`
// and fill in the four fields to sign release builds with your own keystore.
//
// If the file is missing or any field is blank, `hasReleaseSigning` stays false
// and release builds keep using the debug signing config, so that
// `flutter build apk/appbundle --release` still works out of the box (e.g. in
// CI without signing secrets). Never publish an artifact signed with the debug
// key to Google Play.
// ---------------------------------------------------------------------------
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
val hasReleaseSigning: Boolean = if (keystorePropertiesFile.exists()) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
    listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
        .all { !keystoreProperties.getProperty(it).isNullOrBlank() }
} else {
    false
}

android {
    namespace = "com.group22.group22_inventory"

    compileSdk = maxOf(flutter.compileSdkVersion, 35)

    ndkVersion = flutter.ndkVersion

    compileOptions {
        // Required by flutter_local_notifications on Android API 21+.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.group22.group22_inventory"

        minSdk = maxOf(flutter.minSdkVersion, 24)

        targetSdk = flutter.targetSdkVersion

        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        // Only registered when android/key.properties exists and is complete.
        if (hasReleaseSigning) {
            create("release") {
                // Relative paths are resolved against the android/ directory.
                storeFile = rootProject.file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // With key.properties -> real upload key; without it -> debug key
            // (never ship a debug-signed artifact to Google Play).
            signingConfig = if (hasReleaseSigning) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
