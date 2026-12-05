import java.util.Properties
import java.util.Base64

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val releaseKeyFile = rootProject.file("key.properties")
val releaseKeys = Properties().apply {
    if (releaseKeyFile.isFile) {
        releaseKeyFile.inputStream().use { load(it) }
    }
}
val ciKeystore = providers.environmentVariable("NW_PAD_ANDROID_KEYSTORE").orNull
val hasReleaseSigning = releaseKeyFile.isFile || ciKeystore != null

// Match Android's transport policy to the same build flag used by the API client.
val dartDefines = providers.gradleProperty("dart-defines").orNull
    ?.split(",")
    ?.filter { it.isNotBlank() }
    ?.associate {
        val define = String(Base64.getDecoder().decode(it), Charsets.UTF_8)
        define.substringBefore("=") to define.substringAfter("=", "")
    } ?: emptyMap()

fun signingProperty(name: String, environmentVariable: String): String {
    val value = if (ciKeystore == null) {
        releaseKeys.getProperty(name)
    } else {
        providers.environmentVariable(environmentVariable).orNull
    }
    return requireNotNull(value?.takeIf { it.isNotBlank() }) {
        "Missing Android release signing setting '$name'."
    }
}

android {
    namespace = "com.nw.nwpad"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.nw.nwpad"
        manifestPlaceholders["allowCleartextTraffic"] =
            (dartDefines["ALLOW_INSECURE_API"] == "true").toString()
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
        if (hasReleaseSigning) {
            create("release") {
                storeFile = rootProject.file(signingProperty("storeFile", "NW_PAD_ANDROID_KEYSTORE"))
                storePassword = signingProperty("storePassword", "NW_PAD_ANDROID_STORE_PASSWORD")
                keyAlias = signingProperty("keyAlias", "NW_PAD_ANDROID_KEY_ALIAS")
                keyPassword = signingProperty("keyPassword", "NW_PAD_ANDROID_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        getByName("release") {
            if (hasReleaseSigning) {
                signingConfig = signingConfigs.getByName("release")
            }
        }
    }
}

// Debug builds work without release credentials on a fresh checkout.
// Release builds must never silently produce an unsigned APK.
tasks.matching { it.name == "preReleaseBuild" }.configureEach {
    doFirst {
        check(hasReleaseSigning) {
            "Release signing is required. Configure android/key.properties " +
                "or provide the Android signing environment variables."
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
