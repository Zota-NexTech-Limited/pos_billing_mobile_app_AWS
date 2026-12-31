import java.util.Properties
import java.io.File
import java.io.FileInputStream

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}


// ---------------------------------------------------------------------------------
// Paytm device build vs normal phone build – decided by ONE line in
// lib/helper/config.dart:  static const bool isForPaytmDevice = true / false;
//
//  true  → Paytm A910 (Android 6/7): minSdk 23. Must be built with Flutter 3.32.x,
//          because Flutter 3.35+ can't run on Android 6.
//  false → normal phones: minSdk 24, any Flutter version.
//
// minSdk is kept in a variable so the Flutter tool does not rewrite it.
// ---------------------------------------------------------------------------------
val isForPaytmDevice: Boolean = run {
    val config = rootProject.file("../lib/helper/config.dart")
    config.exists() &&
        Regex("""isForPaytmDevice\s*=\s*true\s*;""").containsMatchIn(config.readText())
}

/** Version of the Flutter SDK running this build (from local.properties → flutter.sdk). */
val flutterSdkVersion: String? = run {
    val props = Properties()
    val localProps = rootProject.file("local.properties")
    if (localProps.exists()) localProps.inputStream().use { props.load(it) }
    val sdk = props.getProperty("flutter.sdk") ?: return@run null
    val versionJson = File(sdk, "bin/cache/flutter.version.json")
    val versionFile = File(sdk, "version")
    when {
        versionJson.exists() ->
            Regex("\"frameworkVersion\"\\s*:\\s*\"([^\"]+)\"")
                .find(versionJson.readText())?.groupValues?.get(1)
        versionFile.exists() -> versionFile.readText().trim()
        else -> null
    }
}

/** True for Flutter older than 3.35 – the last ones that still run on Android 6. */
val isOldFlutter: Boolean? = flutterSdkVersion?.let { v ->
    val parts = v.split(".")
    val major = parts.getOrNull(0)?.toIntOrNull() ?: return@let null
    val minor = parts.getOrNull(1)?.toIntOrNull() ?: return@let null
    major < 3 || (major == 3 && minor < 35)
}

if (isForPaytmDevice && isOldFlutter == false) {
    throw GradleException(
        "isForPaytmDevice = true in lib/helper/config.dart, but this is Flutter " +
            "$flutterSdkVersion, which can't run on the Paytm A910 (Android 6). " +
            "Switch Flutter to 3.32.8 first, or set isForPaytmDevice = false."
    )
}
if (!isForPaytmDevice && isOldFlutter == true) {
    logger.warn(
        "Note: isForPaytmDevice = false, but building with Flutter $flutterSdkVersion. " +
            "That works, but normal phone builds should use the latest Flutter."
    )
}
logger.lifecycle(
    "POS Billing: isForPaytmDevice=$isForPaytmDevice, Flutter=${flutterSdkVersion ?: "unknown"}"
)

val appMinSdk = if (isForPaytmDevice) 23 else 24

android {
    namespace = "com.zotanextech.posbilling"
    compileSdk = 36
    ndkVersion = "27.0.12077973"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.zotanextech.posbilling"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = appMinSdk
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
            // Never fall back to the debug key: without key.properties the release build stops
            // (see the check below) instead of producing a debug-signed APK.
            if (keystorePropertiesFile.exists()) {
                signingConfig = signingConfigs.getByName("release")
            }
            // keep the Paytm Bluetooth SDK's classes when the release build is shrunk
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

// Stop a release build when the upload key is missing, rather than shipping an APK
// signed with the public debug key.
gradle.taskGraph.whenReady {
    val buildsRelease = allTasks.any { t ->
        (t.name.startsWith("assemble") || t.name.startsWith("bundle") || t.name.startsWith("package")) &&
            t.name.endsWith("Release")
    }
    if (buildsRelease && !keystorePropertiesFile.exists()) {
        throw GradleException(
            "android/key.properties is missing, so the release build can't be signed with the " +
                "upload key. Add key.properties (and the keystore) and build again."
        )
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
    // * ecrSDK: send Card / UPI payments to a separate Paytm machine over Bluetooth
    //   (Config.isPaytmOnlineConnect – needs Paytm's BT Connect app on the phone)
    implementation(files("libs/ecrSDK-release_v3.3.2.aar"))
    implementation("com.google.code.gson:gson:2.10.1")
    implementation("androidx.appcompat:appcompat:1.7.0")
    // the SDK's payment screen layout uses ConstraintLayout but doesn't bring it along
    implementation("androidx.constraintlayout:constraintlayout:2.1.4")
}

flutter {
    source = "../.."
}
