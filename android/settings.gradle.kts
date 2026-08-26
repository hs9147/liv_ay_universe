pluginManagement {
    val flutterSdkPath =
        run {
            val properties = java.util.Properties()
            file("local.properties").inputStream().use { properties.load(it) }
            val flutterSdkPath = properties.getProperty("flutter.sdk")
            require(flutterSdkPath != null) { "flutter.sdk not set in local.properties" }
            flutterSdkPath
        }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    id("com.android.application") version "9.0.1" apply false
    // START: FlutterFire Configuration
    id("com.google.gms.google-services") version("4.4.4") apply false
    id("com.google.firebase.crashlytics") version("3.0.7") apply false
    // END: FlutterFire Configuration
    id("org.jetbrains.kotlin.android") version "2.3.20" apply false
}

include(":app")

// Unity as a Library (결정 26 — games는 네이티브 임베드).
//
// unityLibrary는 runtime 저장소가 export한 산출물이고 546MB다 — 커밋하지 않는다.
// 그래서 **없는 것이 정상인 상태가 있다**: Unity를 아직 돌리지 않은 개발자, 게임을
// 빼고 만드는 빌드. 없으면 조용히 건너뛰고, 앱은 그대로 빌드된다. 그때 게임 섹션은
// `GameHostPlugin.unityPresent()`가 false라 실행 버튼을 내린다.
//
// 만드는 법: liv_ay_runtime에서 메뉴 Livay ▸ Export Android Library
//   (배치: Unity -batchmode -quit -projectPath . -executeMethod LivayBuild.AndroidLibrary)
//
// 경로는 local.properties의 `livay.unity.export`로 덮어쓸 수 있다. 기본값은 두
// 저장소가 형제로 놓인 배치를 가정한다.
val unityExport: String = run {
    val props = java.util.Properties()
    val local = file("local.properties")
    if (local.exists()) local.inputStream().use { props.load(it) }
    props.getProperty("livay.unity.export")
        ?: file("../../liv_ay_runtime/build/UaaL").absolutePath
}

if (file("$unityExport/unityLibrary/build.gradle").exists()) {
    include(":unityLibrary")
    project(":unityLibrary").projectDir = file("$unityExport/unityLibrary")
    gradle.extra["livayUnityExport"] = unityExport

    // Unity가 export한 build.gradle은 자기 폴더의 gradle.properties를 읽는다고 가정하고
    // 쓰였다(`unityStreamingAssets`, `unity.androidSdkPath` 등). 그런데 gradle은 **루트
    // 프로젝트의 gradle.properties만** 읽는다 — 여기 붙이면 그 파일은 아무도 안 본다.
    // 그래서 `:unityLibrary` 평가 직전에 그 값들을 그 프로젝트에 얹어 준다.
    //
    // 값을 여기 적어 두지 않고 **읽어서** 넣는 이유: SDK·NDK 경로가 절대경로라 커밋하면
    // 다른 개발자의 빌드가 깨지고, Unity가 값을 바꾸면 재export만으로 따라온다.
    val unityProps = java.util.Properties().apply {
        val f = file("$unityExport/gradle.properties")
        if (f.exists()) f.inputStream().use { load(it) }
    }
    gradle.beforeProject {
        if (path == ":unityLibrary") {
            unityProps.forEach { (k, v) ->
                val key = k.toString()
                if (key.startsWith("unity") && !extra.has(key)) extra[key] = v
            }
        }
    }
} else {
    logger.lifecycle("[livay] unityLibrary 없음 — 게임 실행 모듈 없이 빌드합니다 ($unityExport)")
}
