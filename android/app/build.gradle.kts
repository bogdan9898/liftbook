import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing. android/key.properties (not in git) holds one line,
//   signing=/path/to/liftbook-release.properties
// pointing to a file kept next to the keystore, outside the repo, with
// storeFile (relative to that file), keyAlias, storePassword, keyPassword.
// Keep the keystore and that file backed up: Android only installs an
// update over the app if it is signed with the same key.
val releaseSigning: Properties? =
    rootProject.file("key.properties").takeIf { it.exists() }?.let { pointer ->
        val signing = Properties().apply { pointer.inputStream().use { load(it) } }
        val file = file(signing.getProperty("signing"))
        Properties().apply {
            file.inputStream().use { load(it) }
            setProperty("storeFile", file.parentFile.resolve(getProperty("storeFile")).path)
        }
    }

android {
    namespace = "dev.bogdan.liftbook"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "dev.bogdan.liftbook"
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
        manifestPlaceholders["appLabel"] = "Liftbook"
    }

    signingConfigs {
        if (releaseSigning != null) {
            create("release") {
                storeFile = file(releaseSigning.getProperty("storeFile"))
                storePassword = releaseSigning.getProperty("storePassword")
                keyAlias = releaseSigning.getProperty("keyAlias")
                keyPassword = releaseSigning.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        debug {
            // Installs next to the real app, so testing never touches real data.
            applicationIdSuffix = ".debug"
            manifestPlaceholders["appLabel"] = "Liftbook (dev)"
        }
        release {
            // Never the debug key: an APK signed with another key can't be
            // installed over the real app without uninstalling it (and
            // losing its data). Without the key, release builds stop (below).
            signingConfig = signingConfigs.findByName("release")
        }
    }
}

tasks.configureEach {
    if (releaseSigning == null && (name == "packageRelease" || name == "bundleRelease")) {
        doFirst {
            throw GradleException(
                "No release signing key: create android/key.properties with " +
                    "signing=/path/to/liftbook-release.properties (see README, Signing).",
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
