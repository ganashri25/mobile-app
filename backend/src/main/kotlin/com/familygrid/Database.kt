package com.familygrid

import com.zaxxer.hikari.HikariConfig
import com.zaxxer.hikari.HikariDataSource
import java.net.URI
import javax.sql.DataSource

object DatabaseFactory {
    fun create(): HikariDataSource {
        val settings = resolveDatabaseSettings(System.getenv())

        return HikariDataSource(
            HikariConfig().apply {
                jdbcUrl = settings.jdbcUrl
                username = settings.username
                password = settings.password
                driverClassName = "org.postgresql.Driver"
                addDataSourceProperty("sslmode", settings.sslMode)
                addDataSourceProperty("ApplicationName", "familygrid-api")
                maximumPoolSize = 5
                minimumIdle = 1
                connectionTimeout = 10_000
                validationTimeout = 5_000
                maxLifetime = 30 * 60 * 1_000
                initializationFailTimeout = 10_000
                connectionInitSql = "SET TIME ZONE 'UTC'"
                poolName = "familygrid-postgres"
            },
        )
    }
}

internal data class DatabaseSettings(
    val jdbcUrl: String,
    val username: String,
    val password: String,
    val sslMode: String,
)

internal fun resolveDatabaseSettings(environment: Map<String, String>): DatabaseSettings {
    fun required(name: String): String =
        (environment[name] ?: throw IllegalStateException("$name must be configured."))
            .also { require(it.isNotBlank()) { "$name must not be blank." } }

    val jdbcUrl = required("DB_URL")
    require(jdbcUrl.startsWith("jdbc:postgresql://")) {
        "DB_URL must use the jdbc:postgresql:// protocol."
    }

    val uri = URI(jdbcUrl.removePrefix("jdbc:"))
    val host = uri.host?.lowercase()
        ?: throw IllegalArgumentException("DB_URL must include a valid database host.")
    require(!uri.path.isNullOrBlank() && uri.path != "/") {
        "DB_URL must include a database name."
    }
    require(uri.userInfo == null) {
        "DB_URL must not include credentials; configure DB_USER and DB_PASSWORD separately."
    }

    val queryOptions = uri.rawQuery.orEmpty()
        .split('&')
        .mapNotNull { option ->
            option.substringBefore('=').lowercase().takeIf(String::isNotEmpty)
        }
        .toSet()
    require("user" !in queryOptions && "password" !in queryOptions) {
        "DB_URL must not include credentials; configure DB_USER and DB_PASSWORD separately."
    }
    require("sslmode" !in queryOptions) {
        "Configure PostgreSQL TLS with DB_SSL_MODE instead of a DB_URL query parameter."
    }

    val loopbackHost = host in setOf("localhost", "127.0.0.1", "::1", "[::1]")
    val sslMode = environment["DB_SSL_MODE"]
        ?: if (loopbackHost) "disable" else "verify-full"
    require(sslMode == "verify-full" || (sslMode == "disable" && loopbackHost)) {
        "DB_SSL_MODE must be verify-full for remote databases; disable is allowed only on loopback."
    }
    if (environment["APP_ENV"].equals("production", ignoreCase = true)) {
        require(sslMode == "verify-full") {
            "Production database connections require DB_SSL_MODE=verify-full."
        }
    }

    return DatabaseSettings(
        jdbcUrl = jdbcUrl,
        username = required("DB_USER"),
        password = required("DB_PASSWORD"),
        sslMode = sslMode,
    )
}

