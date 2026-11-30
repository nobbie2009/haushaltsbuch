import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Signaturschlüssel: lokal aus android/key.properties, auf GitHub aus Secrets (Umgebungsvariablen).
// Alle Versionen müssen mit demselben Schlüssel signiert sein, sonst lässt Android kein Update zu.
val keyProps = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) load(FileInputStream(f))
}
fun signingValue(prop: String, env: String): String? =
    (keyProps.getProperty(prop) ?: System.getenv(env))?.trim()?.takeIf { it.isNotEmpty() }
val releaseStoreFile = signingValue("storeFile", "HB_KEYSTORE_PATH")

android {
    namespace = "de.haushaltsbuch.haushaltsbuch"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "de.haushaltsbuch.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (releaseStoreFile != null) {
            create("release") {
                storeFile = file(releaseStoreFile)
                storePassword = signingValue("storePassword", "HB_KEYSTORE_PASSWORD")
                // Fehlt der Alias oder das Schlüssel-Passwort, gelten die Werte aus dem Einrichtungsskript.
                keyAlias = signingValue("keyAlias", "HB_KEY_ALIAS") ?: "haushaltsbuch"
                keyPassword = signingValue("keyPassword", "HB_KEY_PASSWORD") ?: signingValue("storePassword", "HB_KEYSTORE_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            // Ohne eigenen Schlüssel (z. B. beim Ausprobieren) wird mit dem Debug-Schlüssel signiert.
            signingConfig = if (releaseStoreFile != null) signingConfigs.getByName("release") else signingConfigs.getByName("debug")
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
