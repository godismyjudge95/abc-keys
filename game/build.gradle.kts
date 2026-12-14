plugins {
    alias(libs.plugins.kotlin.multiplatform)
}

kotlin {
    jvmToolchain(17)
    jvm()
    js {
        browser()
    }

    sourceSets {
        jvmTest.dependencies {
            implementation(libs.junit)
        }
    }
}
