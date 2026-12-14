import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}


android {
    namespace = "com.zotanextech.posbilling"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.zotanextech.posbilling"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 24
        targetSdk = 36
        versionCode = 1
        versionName = "1.0.1"
    }


    signingConfigs {
        // Only create the release signing config when a key.properties file is
        // present. Otherwise the `as String` casts below would throw on a null
        // (missing keystore), failing the whole build.
        if (keystorePropertiesFile.exists()) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = keystoreProperties["storeFile"]?.let { file(it) }
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }


    buildTypes {
        release {
            signingConfig = if (keystorePropertiesFile.exists()) {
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

// Paytm all-in-one (EDC) machine SDKs – used only when Config.isForPaytmDevice is true,
// but always bundled (the app talks to them through MainActivity's method channels).
//  * app-invoke: take a card / UPI payment on the machine (separate debug / release builds;
//    profile uses the release one)
//  * printgenerator: print on the machine's built-in printer (one build for every variant)
dependencies {
    debugImplementation(files("libs/debug/paytm-invoke-debug-1.0.1-5.aar"))
    releaseImplementation(files("libs/release/paytm-invoke-release-1.0.1-5.aar"))
    "profileImplementation"(files("libs/release/paytm-invoke-release-1.0.1-5.aar"))
    implementation(files("libs/printgenerator-debug-2.020.000.aar"))
    implementation("androidx.appcompat:appcompat:1.7.0")
    // the SDK's payment screen layout uses ConstraintLayout but doesn't bring it along
    implementation("androidx.constraintlayout:constraintlayout:2.1.4")
}

flutter {
    source = "../.."
}
