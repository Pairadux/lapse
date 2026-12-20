allprojects {
    repositories {
        google()
        mavenCentral()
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
// Some locked plugin versions (share_plus 7, file_picker 8, flutter_local_notifications
// 19, flutter_timezone 4) pin compileSdk below what their AndroidX dependencies now
// require, which fails the release build. Raise them to Flutter's 36 until they're
// upgraded (ROADMAP Phase 2 dependency majors). Registered before the block below,
// which evaluates the plugins.
subprojects {
    afterEvaluate {
        val android = extensions.findByName("android") ?: return@afterEvaluate
        android.withGroovyBuilder {
            val compileSdk = getProperty("compileSdk") as Int?
            if (compileSdk == null || compileSdk < 36) setProperty("compileSdk", 36)
        }
    }
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
