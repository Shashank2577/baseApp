group = "dev.baseplatform.base_ai_native"
version = "1.0-SNAPSHOT"

buildscript {
    val kotlinVersion = "2.4.0"
    repositories {
        google()
        mavenCentral()
    }

    dependencies {
        classpath("com.android.tools.build:gradle:9.1.0")
        classpath("org.jetbrains.kotlin:kotlin-gradle-plugin:$kotlinVersion")
    }
}

allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

plugins {
    id("com.android.library")
}

android {
    namespace = "dev.baseplatform.base_ai_native"

    compileSdk = 36

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    sourceSets {
        getByName("main") {
            java.srcDirs("src/main/kotlin")
        }
        getByName("test") {
            java.srcDirs("src/test/kotlin")
        }
    }

    defaultConfig {
        minSdk = 26
        consumerProguardFiles("consumer-rules.pro")
    }

    testOptions {
        unitTests {
            isIncludeAndroidResources = true
            all {
                it.useJUnitPlatform()

                it.outputs.upToDateWhen { false }

                it.testLogging {
                    events("passed", "skipped", "failed", "standardOut", "standardError")
                    showStandardStreams = true
                }
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

val desertAnt = "4.2.1"

dependencies {
    // Gemma (and any .litertlm model) on device.
    implementation("com.google.ai.edge.litertlm:litertlm-android:0.19.0")
    // Desert Ant specialists. Weights are fetched by the SDK into the shared model store.
    // Each one brings tens of MB of native code, so an app bundles only the ones it
    // names in its android/gradle.properties, e.g. `baseAiNative.desertAnt=voz`
    // (comma-separated; `none` for none). Without the property, all of them
    // (Burrow). The bridge compiles against all and reports the rest as unsupported.
    val all = listOf("voz", "who", "ear", "clear", "redact", "emo", "gist", "eye", "moderator", "tongue")
    val wanted = (rootProject.findProperty("baseAiNative.desertAnt") as String?)
        ?.split(',')?.map { it.trim() }?.filter { it.isNotEmpty() && it != "none" }
        ?: all
    for (model in all) {
        compileOnly("ai.desertant:$model:$desertAnt")
        if (model in wanted) implementation("ai.desertant:$model:$desertAnt")
    }
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.10.2")

    testImplementation("org.jetbrains.kotlin:kotlin-test")
    testImplementation("org.mockito:mockito-core:5.0.0")
}
