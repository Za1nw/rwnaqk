import java.util.Properties
import java.io.FileInputStream
import org.gradle.api.GradleException

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
    id("com.google.firebase.crashlytics")
}

val localProperties = Properties()
val localPropertiesFile = rootProject.file("local.properties")
if (localPropertiesFile.exists()) {
    localProperties.load(FileInputStream(localPropertiesFile))
}

val rootEnvValues = mutableMapOf<String, String>()
val rootEnvFile = rootProject.file("../.env")
if (rootEnvFile.exists()) {
    rootEnvFile.forEachLine { rawLine ->
        val line = rawLine.trim()
        if (line.isNotEmpty() && !line.startsWith("#")) {
            val eqIndex = line.indexOf('=')
            if (eqIndex > 0) {
                val key = line.substring(0, eqIndex).trim()
                val value = line.substring(eqIndex + 1).trim()
                    .removeSurrounding("\"")
                    .removeSurrounding("'")
                if (key.isNotEmpty()) {
                    rootEnvValues[key] = value
                }
            }
        }
    }
}

val releaseSigningProperties = Properties()
val releaseSigningPropertiesFile = rootProject.file("key.properties")
if (releaseSigningPropertiesFile.exists()) {
    releaseSigningProperties.load(FileInputStream(releaseSigningPropertiesFile))
}

val verifyReleaseSigning = tasks.register("verifyReleaseSigning") {
    doLast {
        val requiredProperties = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
        val missingProperties = requiredProperties.filter {
            releaseSigningProperties.getProperty(it).isNullOrBlank()
        }

        if (missingProperties.isNotEmpty()) {
            throw GradleException(
                "Release signing is not configured. Copy android/key.properties.example " +
                    "to android/key.properties and provide the upload-key values locally."
            )
        }

        val storeFile = rootProject.file(releaseSigningProperties.getProperty("storeFile"))
        if (!storeFile.isFile) {
            throw GradleException(
                "The release keystore configured by android/key.properties was not found."
            )
        }
    }
}

tasks.configureEach {
    if (name in setOf(
            "assembleRelease",
            "bundleRelease",
            "packageRelease",
            "packageReleaseBundle",
            "packageReleaseUniversalApk",
            "signReleaseBundle",
            "zipApksForRelease"
        )
    ) {
        dependsOn(verifyReleaseSigning)
    }
}

val mapsApiKeyAndroid: String = listOf(
    System.getenv("MAPS_API_KEY_ANDROID"),
    project.findProperty("MAPS_API_KEY_ANDROID") as? String,
    rootEnvValues["MAPS_API_KEY_ANDROID"],
    localProperties.getProperty("MAPS_API_KEY_ANDROID"),
    rootEnvValues["GOOGLE_MAPS_API_KEY"],
).firstOrNull { !it.isNullOrBlank() }?.trim() ?: ""

if (mapsApiKeyAndroid.isBlank()) {
    logger.warn("==========================================================================")
    logger.warn("[GoogleMaps] WARNING: MAPS_API_KEY_ANDROID is missing or empty!")
    logger.warn("Google Maps will fail to authenticate tiles on Android.")
    logger.warn("Set MAPS_API_KEY_ANDROID (or GOOGLE_MAPS_API_KEY) in .env or as an env variable.")
    logger.warn("==========================================================================")
}

android {
    namespace = "com.rwnaqk.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.rwnaqk.app"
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

        manifestPlaceholders["MAPS_API_KEY_ANDROID"] = mapsApiKeyAndroid
    }

    signingConfigs {
        create("release") {
            val releaseStoreFile = releaseSigningProperties.getProperty("storeFile")
            if (!releaseStoreFile.isNullOrBlank()) {
                storeFile = rootProject.file(releaseStoreFile)
            }
            storePassword = releaseSigningProperties.getProperty("storePassword")
            keyAlias = releaseSigningProperties.getProperty("keyAlias")
            keyPassword = releaseSigningProperties.getProperty("keyPassword")
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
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
    implementation("com.google.android.libraries.places:places:4.1.0")
    constraints {
        implementation("com.google.guava:guava") {
            version {
                strictly("33.7.2-android")
            }
        }
    }
}
