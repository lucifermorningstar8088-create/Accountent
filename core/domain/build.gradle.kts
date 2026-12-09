plugins {
    kotlin("multiplatform")
    id("com.android.library")
    id("app.cash.sqldelight")
}

kotlin {
    androidTarget()
    jvm("desktop")

    sourceSets {
        commonMain.dependencies {
            implementation("org.jetbrains.kotlinx:kotlinx-datetime:0.6.2")
            implementation("app.cash.sqldelight:runtime:2.0.2")
        }
        androidMain.dependencies {
            implementation("app.cash.sqldelight:android-driver:2.0.2")
        }
        val desktopMain by getting {
            dependencies {
                implementation("app.cash.sqldelight:sqlite-driver:2.0.2")
            }
        }
        commonTest.dependencies {
            implementation(kotlin("test"))
            implementation("org.jetbrains.kotlinx:kotlinx-coroutines-test:1.9.0")
            implementation("app.cash.sqldelight:sqlite-driver:2.0.2")
        }
    }
}

sqldelight {
    databases {
        create("AccountentDatabase") {
            packageName.set("com.accountent.db")
        }
    }
}

android {
    namespace = "com.accountent.core"
    compileSdk = 35
    defaultConfig {
        minSdk = 26
    }
}
