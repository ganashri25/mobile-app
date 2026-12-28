package com.familygrid

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith

class DatabaseSettingsTest {
    private val localEnvironment = mapOf(
        "DB_URL" to "jdbc:postgresql://localhost:5432/familygrid",
        "DB_USER" to "familygrid_app",
        "DB_PASSWORD" to "test-password",
    )

    @Test
    fun `requires an explicit database URL`() {
        val error = assertFailsWith<IllegalStateException> {
            resolveDatabaseSettings(emptyMap())
        }

        assertEquals("DB_URL must be configured.", error.message)
    }

    @Test
    fun `allows plaintext only for local development`() {
        val settings = resolveDatabaseSettings(localEnvironment)

        assertEquals("disable", settings.sslMode)
    }

    @Test
    fun `requires verified TLS for remote databases`() {
        val remoteEnvironment = localEnvironment + (
            "DB_URL" to "jdbc:postgresql://db.example.test:5432/familygrid"
        )

        val settings = resolveDatabaseSettings(remoteEnvironment)

        assertEquals("verify-full", settings.sslMode)
    }

    @Test
    fun `rejects plaintext connections to remote databases`() {
        val remoteEnvironment = localEnvironment + mapOf(
            "DB_URL" to "jdbc:postgresql://db.example.test:5432/familygrid",
            "DB_SSL_MODE" to "disable",
        )

        assertFailsWith<IllegalArgumentException> {
            resolveDatabaseSettings(remoteEnvironment)
        }
    }

    @Test
    fun `rejects credentials embedded in the JDBC URL`() {
        val environment = localEnvironment + (
            "DB_URL" to "jdbc:postgresql://familygrid_app:secret@localhost:5432/familygrid"
        )

        assertFailsWith<IllegalArgumentException> {
            resolveDatabaseSettings(environment)
        }
    }

    @Test
    fun `rejects credentials embedded in JDBC query parameters`() {
        val environment = localEnvironment + (
            "DB_URL" to "jdbc:postgresql://localhost:5432/familygrid?password=secret"
        )

        assertFailsWith<IllegalArgumentException> {
            resolveDatabaseSettings(environment)
        }
    }

    @Test
    fun `requires TLS mode to be configured outside the JDBC URL`() {
        val environment = localEnvironment + (
            "DB_URL" to "jdbc:postgresql://localhost:5432/familygrid?sslmode=disable"
        )

        assertFailsWith<IllegalArgumentException> {
            resolveDatabaseSettings(environment)
        }
    }

    @Test
    fun `production requires verified TLS even for loopback`() {
        val productionEnvironment = localEnvironment + mapOf(
            "APP_ENV" to "production",
            "DB_SSL_MODE" to "disable",
        )

        assertFailsWith<IllegalArgumentException> {
            resolveDatabaseSettings(productionEnvironment)
        }
    }
}
