package com.familygrid.persistence

import java.time.Instant
import javax.sql.DataSource

class PasswordResetRepository(private val dataSource: DataSource) {
    fun findUserIdByEmail(email: String): Long? = dataSource.read { connection ->
        connection.prepareStatement("SELECT id FROM users WHERE email = ?").use { statement ->
            statement.setString(1, email)
            statement.executeQuery().use { result ->
                if (result.next()) result.getLong("id") else null
            }
        }
    }

    fun create(userId: Long, tokenHash: String, expiresAt: Instant) {
        dataSource.transaction { connection ->
            connection.prepareStatement(
                "DELETE FROM password_reset_tokens WHERE expires_at <= NOW() OR used_at IS NOT NULL",
            ).use { it.executeUpdate() }
            connection.prepareStatement(
                """
                UPDATE password_reset_tokens
                SET used_at = NOW()
                WHERE user_id = ? AND used_at IS NULL
                """.trimIndent(),
            ).use { statement ->
                statement.setLong(1, userId)
                statement.executeUpdate()
            }
            connection.prepareStatement(
                """
                INSERT INTO password_reset_tokens (user_id, token_hash, expires_at)
                VALUES (?, ?, ?)
                """.trimIndent(),
            ).use { statement ->
                statement.setLong(1, userId)
                statement.setString(2, tokenHash)
                statement.setTimestamp(3, java.sql.Timestamp.from(expiresAt))
                statement.executeUpdate()
            }
        }
    }

    fun discard(tokenHash: String) {
        dataSource.read { connection ->
            connection.prepareStatement(
                "DELETE FROM password_reset_tokens WHERE token_hash = ? AND used_at IS NULL",
            ).use { statement ->
                statement.setString(1, tokenHash)
                statement.executeUpdate()
            }
        }
    }

    fun consumeAndChangePassword(tokenHash: String, passwordHash: String): Boolean =
        dataSource.transaction { connection ->
            val userId = connection.prepareStatement(
                """
                UPDATE password_reset_tokens
                SET used_at = NOW()
                WHERE token_hash = ? AND used_at IS NULL AND expires_at > NOW()
                RETURNING user_id
                """.trimIndent(),
            ).use { statement ->
                statement.setString(1, tokenHash)
                statement.executeQuery().use { result ->
                    if (result.next()) result.getLong("user_id") else null
                }
            } ?: return@transaction false

            connection.prepareStatement(
                "UPDATE users SET password_hash = ? WHERE id = ?",
            ).use { statement ->
                statement.setString(1, passwordHash)
                statement.setLong(2, userId)
                check(statement.executeUpdate() == 1) { "Password reset user no longer exists." }
            }
            connection.prepareStatement(
                """
                UPDATE auth_sessions
                SET revoked_at = NOW()
                WHERE user_id = ? AND revoked_at IS NULL
                """.trimIndent(),
            ).use { statement ->
                statement.setLong(1, userId)
                statement.executeUpdate()
            }
            connection.prepareStatement(
                """
                UPDATE password_reset_tokens
                SET used_at = NOW()
                WHERE user_id = ? AND used_at IS NULL
                """.trimIndent(),
            ).use { statement ->
                statement.setLong(1, userId)
                statement.executeUpdate()
            }
            true
        }
}
