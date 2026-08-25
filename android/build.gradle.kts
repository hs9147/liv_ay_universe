allprojects {
    repositories {
        google()
        mavenCentral()
        // unityLibrary가 libs/에 끼고 오는 aar·jar. Unity가 만든 build.gradle이
        // 이 저장소를 전제한다 — 없으면 unityLibrary 평가가 의존성을 못 찾는다.
        val unityLib = rootProject.findProject(":unityLibrary")
        if (unityLib != null) {
            flatDir { dirs(unityLib.projectDir.resolve("libs")) }
        }
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    // unityLibrary는 빼야 한다 — :app이 unityLibrary에 의존하므로 서로 먼저
    // 평가되기를 기다리다 순환에 걸린다.
    if (project.name != "unityLibrary") {
        project.evaluationDependsOn(":app")
        return@subprojects
    }

    // Unity가 만든 unityLibrary/build.gradle은 export 트리의 gradle.properties에 있는
    // 값들(`unityStreamingAssets`, `unity.*`)을 그대로 쓴다. 그 파일은 우리 빌드가
    // 읽지 않으므로, 평가 직전에 실어 준다.
    //
    // 여기 베껴 두지 않는 이유: 그 값들은 export할 때마다 Unity가 다시 쓴다
    // (SDK·NDK 절대경로, abiFilters, minSdk…). 베끼면 export와 조용히 갈린다.
    project.beforeEvaluate {
        val propsFile = project.projectDir.parentFile.resolve("gradle.properties")
        if (!propsFile.exists()) {
            logger.warn("[livay] ${propsFile} 없음 — unityLibrary 평가가 실패할 수 있습니다")
            return@beforeEvaluate
        }
        val props = java.util.Properties()
        propsFile.inputStream().use { props.load(it) }
        props.forEach { key, value ->
            project.extensions.extraProperties.set(key.toString(), value.toString())
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
