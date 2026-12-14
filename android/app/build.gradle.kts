import java.net.URI
import java.util.Base64

plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.jomcharge"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.example.jomcharge"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

// Release builds must point at a real HTTPS API. Flutter passes
// --dart-define values to Gradle as base64-encoded "dart-defines".
val dartDefines = providers.gradleProperty("dart-defines").orElse("")
val verifyReleaseApiEndpoint by tasks.registering {
    val encodedDefines = dartDefines
    doLast {
        val apiEndpoint = encodedDefines.get()
            .split(",")
            .filter { it.isNotBlank() }
            .map { String(Base64.getDecoder().decode(it), Charsets.UTF_8) }
            .firstOrNull { it.startsWith("API_ENDPOINT=") }
            ?.removePrefix("API_ENDPOINT=")
            ?.trim()
            .orEmpty()
        val uri = runCatching { URI(apiEndpoint) }.getOrNull()
        if (uri == null || uri.scheme != "https" || uri.host.isNullOrBlank()) {
            throw GradleException(
                "Release builds need an HTTPS API endpoint: " +
                    "--dart-define=API_ENDPOINT=https://your-domain.example/get_stations.php"
            )
        }
    }
}
tasks.matching { it.name == "preReleaseBuild" }.configureEach {
    dependsOn(verifyReleaseApiEndpoint)
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
