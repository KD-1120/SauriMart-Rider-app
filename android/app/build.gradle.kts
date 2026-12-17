import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Firebase config for FCM, downloaded from the Firebase console (project
// saurimart-dispatch, Android app com.saurimart.rider). Builds work
// without it; push notifications stay off until it is added.
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
    apply(plugin = "com.google.firebase.crashlytics")
} else {
    logger.warn("google-services.json not found: Firebase push notifications and Crashlytics are disabled.")
}

// Release signing properties are stored outside version control.
val keystoreProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}
val releaseSigningFields = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
val releaseSigningConfigured = releaseSigningFields.all {
    !keystoreProperties.getProperty(it).isNullOrBlank()
}

val validateReleaseSigning = tasks.register("validateReleaseSigning") {
    doLast {
        check(releaseSigningConfigured) {
            "Release signing requires storeFile, storePassword, keyAlias and keyPassword in android/key.properties."
        }
        check(file(keystoreProperties.getProperty("storeFile")).isFile) {
            "Release signing keystore was not found; check storeFile in android/key.properties."
        }
    }
}
tasks.configureEach {
    if (name == "preReleaseBuild") dependsOn(validateReleaseSigning)
}

// Google Maps/Navigation key: the GOOGLE_NAVIGATION_ANDROID_KEY environment
// variable (CI), else android/secrets.properties (git-ignored, local builds).
// The key is restricted to com.saurimart.rider and the signing SHA-1s.
val secretProperties = Properties().apply {
    val file = rootProject.file("secrets.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}
val navigationKey: String = providers.environmentVariable("GOOGLE_NAVIGATION_ANDROID_KEY")
    .orElse(secretProperties.getProperty("GOOGLE_NAVIGATION_ANDROID_KEY") ?: "")
    .get()
if (navigationKey.isBlank()) {
    logger.warn("Google Maps and Navigation have no Android API key; configure GOOGLE_NAVIGATION_ANDROID_KEY before building.")
}

android {
    namespace = "com.saurimart.saurimart_rider"
    // flutter_local_notifications 23 and androidx.core 1.19 need API 37 to
    // compile. This only changes compile-time APIs; targetSdk/minSdk are unchanged.
    compileSdk = maxOf(flutter.compileSdkVersion, 37)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Matches the published SauriMart Rider app and its Firebase registration.
        // The namespace above can differ: it only names the Kotlin package and R class.
        applicationId = "com.saurimart.rider"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 24
        manifestPlaceholders["navigationKey"] = navigationKey
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (releaseSigningConfigured) {
            create("release") {
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release")
            // The Navigation SDK's map loads its own assets (location dot,
            // chevrons, compass, raw renderer files) by name, which the
            // resource shrinker cannot see. With shrinking on, those assets
            // were removed from the release APK and the map never became
            // ready (blank map). Code shrinking (R8) stays on.
            isShrinkResources = false
        }
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs_nio:2.1.5")
    // Same version google_navigation_flutter 0.13.0 uses; lets MainActivity's
    // map diagnostics create a plain MapView. Keep in step with the plugin.
    implementation("com.google.android.libraries.navigation:navigation:8.1.0")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
