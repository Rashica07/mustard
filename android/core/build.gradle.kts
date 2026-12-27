plugins { id("org.jetbrains.kotlin.jvm"); id("org.jetbrains.kotlin.plugin.serialization") }

kotlin { jvmToolchain(21) }

dependencies {
    implementation("org.jetbrains.kotlinx:kotlinx-serialization-json:1.13.0")
    api("androidx.sqlite:sqlite:2.7.1")
    api("org.jetbrains.kotlinx:kotlinx-coroutines-core:1.10.2")
    testImplementation(kotlin("test"))
    // A real SQLite for the tests. It has no encryption; that is checked on the emulator.
    testImplementation("androidx.sqlite:sqlite-bundled:2.7.1")
}

// The same files the Mac tests read.
val contracts = rootDir.resolve("../contracts")
tasks.test { useJUnitPlatform(); inputs.dir(contracts); systemProperty("contracts", contracts.path) }
