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
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}

// CI diagnostics: surface the toolchain and root cause in GitHub annotations.
println("::notice title=Build env::Gradle ${gradle.gradleVersion} Java ${System.getProperty("java.version")}")
gradle.buildFinished {
    val failure = this.failure
    if (failure != null) {
        var cause: Throwable? = failure
        val chain = StringBuilder()
        while (cause != null) {
            chain.append(cause.javaClass.simpleName).append(": ")
                .append(cause.message?.replace("\r", "")?.replace("\n", " | ")).append(" <- ")
            cause = cause.cause
        }
        println("::error title=Gradle build failure::" + chain.toString().take(12000))
    }
}
