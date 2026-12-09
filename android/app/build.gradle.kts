import java.io.FileInputStream
import java.io.IOException
import java.security.GeneralSecurityException
import java.security.KeyStore
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

val signingPropertiesFile = rootProject.file("key.properties")
val releaseSigningProperties = if (signingPropertiesFile.exists()) {
    val properties = Properties()
    try {
        FileInputStream(signingPropertiesFile).use { properties.load(it) }
    } catch (_: IOException) {
        throw GradleException("Could not read android/key.properties.")
    } catch (_: IllegalArgumentException) {
        throw GradleException("Invalid properties format in android/key.properties.")
    }

    val missingFields = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
        .filter { properties.getProperty(it).isNullOrBlank() }
    if (missingFields.isNotEmpty()) {
        throw GradleException("Missing required fields in android/key.properties: ${missingFields.joinToString()}.")
    }
    properties
} else {
    null
}

android {
    namespace = "com.kampuslostfound.mobile"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.campuslostfound.mobile"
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

    val releaseSigningConfig = releaseSigningProperties?.let { properties ->
        val keystore = try {
            rootProject.file(properties.getProperty("storeFile"))
        } catch (_: IllegalArgumentException) {
            throw GradleException("storeFile in android/key.properties must be a valid keystore path.")
        }
        if (!keystore.isFile || !keystore.canRead()) {
            throw GradleException("storeFile in android/key.properties must point to an existing, readable keystore file.")
        }
        val password = properties.getProperty("storePassword")
        val invalidKeystoreMessage = "Could not open the release keystore. Check storeFile and storePassword in android/key.properties."
        try {
            KeyStore.getInstance(keystore, password.toCharArray())
        } catch (_: IOException) {
            throw GradleException(invalidKeystoreMessage)
        } catch (_: GeneralSecurityException) {
            throw GradleException(invalidKeystoreMessage)
        }

        signingConfigs.create("release") {
            storeFile = keystore
            storePassword = password
            keyAlias = properties.getProperty("keyAlias")
            keyPassword = properties.getProperty("keyPassword")
        }
    }

    buildTypes {
        release {
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
            // Use debug signing without key.properties for local release verification only.
            signingConfig = releaseSigningConfig ?: signingConfigs.getByName("debug")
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
