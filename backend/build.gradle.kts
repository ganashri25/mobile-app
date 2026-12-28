plugins {
    kotlin("jvm") version "2.5.0"
    kotlin("plugin.serialization") version "2.5.0"
    id("io.ktor.plugin") version "3.6.3"
    application
}

group = "com.familygrid"
version = "0.1.0"

application {
    mainClass.set("com.familygrid.ApplicationKt")
}

java {
    sourceCompatibility = JavaVersion.VERSION_17
    targetCompatibility = JavaVersion.VERSION_17
}

repositories {
    mavenCentral()
}

dependencies {
    implementation("io.ktor:ktor-server-core-jvm:3.6.3")
    implementation("io.ktor:ktor-server-netty-jvm:3.6.3")
    implementation("io.ktor:ktor-server-content-negotiation-jvm:3.6.3")
    implementation("io.ktor:ktor-serialization-kotlinx-json-jvm:3.6.3")
    implementation("io.ktor:ktor-server-cors-jvm:3.6.3")
    implementation("io.ktor:ktor-server-auth-jwt-jvm:3.6.3")
    implementation("io.ktor:ktor-server-status-pages-jvm:3.6.3")
    implementation("com.zaxxer:HikariCP:7.0.2")
    implementation("org.mindrot:jbcrypt:0.4")
    implementation("org.eclipse.angus:angus-mail:2.0.3")
    runtimeOnly("org.postgresql:postgresql:42.7.7")
    testImplementation("io.ktor:ktor-server-test-host-jvm:3.6.3")
    testImplementation("org.testcontainers:junit-jupiter:1.21.3")
    testImplementation("org.testcontainers:postgresql:1.21.3")
    testImplementation(kotlin("test"))
}

kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
    }

    tasks.test {
        useJUnitPlatform()
    }
}
