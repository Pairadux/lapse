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
// file_picker 8.x compiles against API 34, but its flutter_plugin_android_lifecycle
// dependency requires 36. Remove once file_picker is upgraded or dropped (ROADMAP
// Phase 2). Registered before the block below, which evaluates the plugins.
subprojects {
    if (name == "file_picker") {
        afterEvaluate {
            extensions.getByName("android").withGroovyBuilder { setProperty("compileSdk", 36) }
        }
    }
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
