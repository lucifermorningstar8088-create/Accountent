package com.accountent.core

import android.content.Context
import app.cash.sqldelight.db.SqlDriver
import app.cash.sqldelight.driver.android.AndroidSqliteDriver
import com.accountent.db.AccountentDatabase

/** Android SQLite driver. Database is stored in the app's private files area. */
class DatabaseDriverFactory(private val context: Context) {
    fun createDriver(): SqlDriver =
        AndroidSqliteDriver(AccountentDatabase.Schema, context, "accountent.db")
}
