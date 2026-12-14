plugins {
    alias(libs.plugins.kotlin.multiplatform)
}

kotlin {
    js {
        browser {
            commonWebpackConfig {
                outputFileName = "abc-keys.js"
            }
        }
        binaries.executable()
    }

    sourceSets {
        jsMain {
            // Served as raw/, drawable-nodpi/ and font/, the same files the Android app packs.
            resources.srcDir("../shared/res")
            dependencies {
                implementation(project(":game"))
                implementation(libs.kotlinx.coroutines.core)
                implementation(npm("@rive-app/canvas", libs.versions.riveWeb.get()))
            }
        }
    }
}

/** The commit, in the page's script and style URLs, so Cloudflare and browsers fetch new ones after a deploy. */
val commit = providers.exec { commandLine("git", "rev-parse", "--short", "HEAD") }.standardOutput.asText.map { it.trim() }

tasks.named<ProcessResources>("jsProcessResources") {
    inputs.property("commit", commit)
    filesMatching("index.html") { filter { it.replace("@COMMIT@", commit.get()) } }
}
