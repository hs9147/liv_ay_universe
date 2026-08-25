plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    id("com.google.firebase.crashlytics")
    // END: FlutterFire Configuration
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.chofam.livay.universe"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.chofam.livay.universe"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // Unity(unityLibrary)가 25를 요구한다 — `unity.minSdkVersion=25`.
        // 게임을 뺀 빌드에서도 25로 두는 이유: 여기서 갈라 놓으면 같은 앱의 배포본이
        // 지원 기기 목록부터 달라진다. 25는 Android 7.1이라 실질적 손실이 없다.
        minSdk = maxOf(flutter.minSdkVersion, 25)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        // Unity는 ARM64만 빌드한다(PlayerSettings). 다른 ABI를 열어 두면 그 기기에서
        // 앱은 깔리고 게임만 죽는다 — 깔리지 않는 편이 낫다.
        if (rootProject.findProject(":unityLibrary") != null) {
            ndk { abiFilters.add("arm64-v8a") }
        }
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

// Unity as a Library — 없으면 없는 대로 빌드된다(settings.gradle.kts 참조).
dependencies {
    if (rootProject.findProject(":unityLibrary") != null) {
        implementation(project(":unityLibrary"))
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
