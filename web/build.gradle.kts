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
