package com.kiqa.mustard.core.data

import androidx.sqlite.SQLiteConnection
import androidx.sqlite.SQLiteStatement

// The little that is needed on top of the SQLite driver.

/** Opens a database file. [passphrase] is the SQLCipher key; the desktop test driver has no encryption and ignores it. */
typealias Opener = (path: String, passphrase: String) -> SQLiteConnection

private fun SQLiteStatement.bind(args: Array<out Any?>) = args.forEachIndexed { i, a ->
    val at = i + 1
    when (a) {
        null -> bindNull(at)
        is String -> bindText(at, a)
        is Long -> bindLong(at, a)
        is Int -> bindLong(at, a.toLong())
        is ByteArray -> bindBlob(at, a)
        else -> error("cannot store $a")
    }
}

class Row(private val s: SQLiteStatement) {
    private val names = (0 until s.getColumnCount()).associateBy { s.getColumnName(it) }
    private fun at(name: String) = names[name] ?: error("no column $name")
    fun text(name: String): String = s.getText(at(name))
    fun textOrNull(name: String): String? = at(name).let { if (s.isNull(it)) null else s.getText(it) }
    fun long(name: String): Long = s.getLong(at(name))
    fun longOrNull(name: String): Long? = at(name).let { if (s.isNull(it)) null else s.getLong(it) }
    fun blob(name: String): ByteArray = s.getBlob(at(name))
}

fun <T> SQLiteConnection.query(sql: String, vararg args: Any?, map: (Row) -> T): List<T> = prepare(sql).use { s ->
    s.bind(args)
    val out = mutableListOf<T>()
    var row: Row? = null
    while (s.step()) out += map(row ?: Row(s).also { row = it })
    out
}

fun SQLiteConnection.run(sql: String, vararg args: Any?) = prepare(sql).use { s -> s.bind(args); while (s.step()) Unit }

/** The first column of the first row. */
fun SQLiteConnection.textValue(sql: String, vararg args: Any?): String? = prepare(sql).use { s -> s.bind(args); if (s.step() && !s.isNull(0)) s.getText(0) else null }
fun SQLiteConnection.number(sql: String, vararg args: Any?): Long = textValue(sql, *args)?.toLongOrNull() ?: 0

fun <T> SQLiteConnection.transaction(work: () -> T): T {
    run("BEGIN IMMEDIATE")
    try { return work().also { run("COMMIT") } }
    catch (e: Throwable) { runCatching { run("ROLLBACK") }; throw e }
}

/** Runs a .sql file. A statement ends at an unindented line that ends with ";". */
fun SQLiteConnection.script(sql: String) {
    val current = StringBuilder()
    for (line in sql.lines()) {
        if (line.startsWith("--")) continue
        current.appendLine(line)
        if (line.endsWith(";") && !line.startsWith(" ")) { run(current.toString().trim()); current.clear() }
    }
    require(current.isBlank()) { "unfinished statement: $current" }
}
