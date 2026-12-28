package com.familygrid.persistence

import java.sql.Connection
import java.sql.ResultSet
import java.sql.SQLException
import java.sql.Timestamp
import java.time.Instant
import java.time.LocalDate
import java.time.OffsetDateTime
import javax.sql.DataSource

inline fun <T> DataSource.read(block: (Connection) -> T): T =
    connection.use(block)

inline fun <T> DataSource.transaction(block: (Connection) -> T): T =
    connection.use { connection ->
        connection.autoCommit = false
        try {
            block(connection).also { connection.commit() }
        } catch (failure: SQLException) {
            connection.rollback()
            throw failure
        } catch (failure: RuntimeException) {
            connection.rollback()
            throw failure
        }
    }

fun ResultSet.requiredInstant(column: String): String =
    getTimestamp(column).toInstant().toString()

fun ResultSet.optionalLong(column: String): Long? =
    getLong(column).let { value -> if (wasNull()) null else value }

fun ResultSet.optionalDouble(column: String): Double? =
    getDouble(column).let { value -> if (wasNull()) null else value }

fun String.toSqlTimestamp(): Timestamp =
    Timestamp.from(OffsetDateTime.parse(this).toInstant())

fun String.toSqlDate(): java.sql.Date =
    java.sql.Date.valueOf(LocalDate.parse(this))

fun Instant.toSqlTimestamp(): Timestamp = Timestamp.from(this)
