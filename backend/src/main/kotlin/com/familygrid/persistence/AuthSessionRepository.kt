package com.familygrid.persistence

import java.time.Instant
import java.util.UUID
import javax.sql.DataSource

class AuthSessionRepository(private val dataSource: DataSource) {
    fun create(userId: Long, tokenId: UUID, expiresAt: Instant) {
        dataSource.transaction { connection ->
            connection.prepareStatement(
                "DELETE FROM auth_sessions WHERE expires_at <= NOW() OR revoked_at IS NOT NULL",
            ).use { it.executeUpdate() }
            connection.prepareStatement(
                """
                INSERT INTO auth_sessions (token_id, user_id, expires_at)
                VALUES (?, ?, ?)
                """.trimIndent(),
            ).use { statement ->
                statement.setObject(1, tokenId)
                statement.setLong(2, userId)
                statement.setTimestamp(3, java.sql.Timestamp.from(expiresAt))
                statement.executeUpdate()
            }
        }
    }

    fun isActive(userId: Long, tokenId: UUID): Boolean =
        dataSource.read { connection ->
            connection.prepareStatement(
                """
                SELECT 1
                FROM auth_sessions
                WHERE token_id = ? AND user_id = ?
                  AND revoked_at IS NULL AND expires_at > NOW()
                """.trimIndent(),
            ).use { statement ->
                statement.setObject(1, tokenId)
                statement.setLong(2, userId)
                statement.executeQuery().use { result -> result.next() }
            }
        }

    fun revoke(userId: Long, tokenId: UUID): Boolean =
        dataSource.read { connection ->
            connection.prepareStatement(
                """
                UPDATE auth_sessions
                SET revoked_at = NOW()
                WHERE token_id = ? AND user_id = ? AND revoked_at IS NULL
                """.trimIndent(),
            ).use { statement ->
                statement.setObject(1, tokenId)
                statement.setLong(2, userId)
                statement.executeUpdate() == 1
            }
        }
}
