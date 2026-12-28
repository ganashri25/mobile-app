package com.familygrid.persistence

import com.familygrid.model.UserProfile
import java.sql.Connection
import javax.sql.DataSource

data class AccountRecord(
    val profile: UserProfile,
    val passwordHash: String,
)

class UserRepository(private val dataSource: DataSource) {
    fun findForLogin(email: String): AccountRecord? = dataSource.read { connection ->
        connection.prepareStatement(
            """
            SELECT id, email, display_name, password_hash, created_at, updated_at
            FROM users
            WHERE email = ?
            """.trimIndent(),
        ).use { statement ->
            statement.setString(1, email)
            statement.executeQuery().use { result ->
                if (result.next()) result.toAccountRecord() else null
            }
        }
    }

    fun findById(userId: Long): UserProfile? = dataSource.read { connection ->
        connection.prepareStatement(
            """
            SELECT id, email, display_name, created_at, updated_at
            FROM users WHERE id = ?
            """.trimIndent(),
        ).use { statement ->
            statement.setLong(1, userId)
            statement.executeQuery().use { result ->
                if (result.next()) result.toUserProfile() else null
            }
        }
    }

    fun create(email: String, displayName: String, passwordHash: String): UserProfile =
        dataSource.read { connection ->
            connection.createUser(email, displayName, passwordHash)
        }

    fun updateDisplayName(userId: Long, displayName: String): UserProfile? =
        dataSource.read { connection ->
            connection.prepareStatement(
                """
                UPDATE users
                SET display_name = ?
                WHERE id = ?
                RETURNING id, email, display_name, created_at, updated_at
                """.trimIndent(),
            ).use { statement ->
                statement.setString(1, displayName)
                statement.setLong(2, userId)
                statement.executeQuery().use { result ->
                    if (result.next()) result.toUserProfile() else null
                }
            }
        }

    private fun Connection.createUser(
        email: String,
        displayName: String,
        passwordHash: String,
    ): UserProfile =
        prepareStatement(
            """
            INSERT INTO users (email, display_name, password_hash)
            VALUES (?, ?, ?)
            RETURNING id, email, display_name, created_at, updated_at
            """.trimIndent(),
        ).use { statement ->
            statement.setString(1, email)
            statement.setString(2, displayName)
            statement.setString(3, passwordHash)
            statement.executeQuery().use { result ->
                check(result.next()) { "User insert did not return a row." }
                result.toUserProfile()
            }
        }
}

private fun java.sql.ResultSet.toAccountRecord() =
    AccountRecord(
        profile = toUserProfile(),
        passwordHash = getString("password_hash"),
    )

private fun java.sql.ResultSet.toUserProfile() =
    UserProfile(
        id = getLong("id"),
        email = getString("email"),
        displayName = getString("display_name"),
        createdAt = requiredInstant("created_at"),
        updatedAt = requiredInstant("updated_at"),
    )
