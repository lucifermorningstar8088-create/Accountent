package com.accountent.core

import app.cash.sqldelight.db.SqlDriver
import app.cash.sqldelight.driver.jdbc.sqlite.JdbcSqliteDriver
import com.accountent.db.AccountentDatabase
import java.io.File

/** Windows/JVM SQLite driver. Caller supplies a stable app-data database path. */
class DatabaseDriverFactory(databaseFile: File) {
    private val normalizedFile = databaseFile.absoluteFile

    fun createDriver(): SqlDriver {
        normalizedFile.parentFile?.mkdirs()
        val driver = JdbcSqliteDriver("jdbc:sqlite:${normalizedFile.path}")
        if (!normalizedFile.exists() || normalizedFile.length() == 0L) {
            AccountentDatabase.Schema.create(driver)
        }
        return driver
    }
}
