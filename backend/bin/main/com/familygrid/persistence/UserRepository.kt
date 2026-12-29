package com.familygrid.persistence

import com.familygrid.model.UpdateUserSettingsRequest
import com.familygrid.model.UserProfile
import com.familygrid.model.UserSettingsDto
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

    fun findPasswordHashById(userId: Long): String? =
        dataSource.read { connection ->
            connection.prepareStatement(
                "SELECT password_hash FROM users WHERE id = ?",
            ).use { statement ->
                statement.setLong(1, userId)
                statement.executeQuery().use { result ->
                    if (result.next()) result.getString("password_hash") else null
                }
            }
        }

    fun updatePassword(userId: Long, passwordHash: String): Boolean =
        dataSource.read { connection ->
            connection.prepareStatement(
                "UPDATE users SET password_hash = ? WHERE id = ?",
            ).use { statement ->
                statement.setString(1, passwordHash)
                statement.setLong(2, userId)
                statement.executeUpdate() == 1
            }
        }

    fun deleteAccount(userId: Long): Boolean =
        dataSource.transaction { connection ->
            connection.prepareStatement(
                """
                DELETE FROM families f
                WHERE EXISTS (
                    SELECT 1
                    FROM family_members fm
                    WHERE fm.family_id = f.id
                      AND fm.user_id = ?
                      AND fm.membership_role = 'owner'
                )
                AND NOT EXISTS (
                    SELECT 1
                    FROM family_members other
                    WHERE other.family_id = f.id
                      AND other.user_id IS NOT NULL
                      AND other.user_id <> ?
                )
                """.trimIndent(),
            ).use { statement ->
                statement.setLong(1, userId)
                statement.setLong(2, userId)
                statement.executeUpdate()
            }

            connection.prepareStatement(
                "DELETE FROM users WHERE id = ?",
            ).use { statement ->
                statement.setLong(1, userId)
                statement.executeUpdate() == 1
            }
        }

    fun findSettings(userId: Long): UserSettingsDto =
        dataSource.read { connection ->
            connection.prepareStatement(
                """
                SELECT notifications_enabled, email_notifications, measurement_unit,
                       theme_mode, updated_at
                FROM user_settings
                WHERE user_id = ?
                """.trimIndent(),
            ).use { statement ->
                statement.setLong(1, userId)
                statement.executeQuery().use { result ->
                    if (result.next()) result.toUserSettingsDto() else UserSettingsDto()
                }
            }
        }

    fun upsertSettings(userId: Long, request: UpdateUserSettingsRequest): UserSettingsDto =
        dataSource.read { connection ->
            connection.prepareStatement(
                """
                INSERT INTO user_settings (
                    user_id,
                    notifications_enabled,
                    email_notifications,
                    measurement_unit,
                    theme_mode
                )
                VALUES (
                    ?,
                    COALESCE(?, TRUE),
                    COALESCE(?, TRUE),
                    COALESCE(?, 'cm'),
                    COALESCE(?, 'system')
                )
                ON CONFLICT (user_id) DO UPDATE SET
                    notifications_enabled = COALESCE(?, user_settings.notifications_enabled),
                    email_notifications = COALESCE(?, user_settings.email_notifications),
                    measurement_unit = COALESCE(?, user_settings.measurement_unit),
                    theme_mode = COALESCE(?, user_settings.theme_mode)
                RETURNING notifications_enabled, email_notifications, measurement_unit,
                          theme_mode, updated_at
                """.trimIndent(),
            ).use { statement ->
                statement.setLong(1, userId)
                statement.setObject(2, request.notificationsEnabled)
                statement.setObject(3, request.emailNotifications)
                statement.setString(4, request.measurementUnit)
                statement.setString(5, request.themeMode)
                statement.setObject(6, request.notificationsEnabled)
                statement.setObject(7, request.emailNotifications)
                statement.setString(8, request.measurementUnit)
                statement.setString(9, request.themeMode)
                statement.executeQuery().use { result ->
                    check(result.next()) { "User settings upsert did not return a row." }
                    result.toUserSettingsDto()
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

private fun java.sql.ResultSet.toUserSettingsDto() =
    UserSettingsDto(
        notificationsEnabled = getBoolean("notifications_enabled"),
        emailNotifications = getBoolean("email_notifications"),
        measurementUnit = getString("measurement_unit"),
        themeMode = getString("theme_mode"),
        updatedAt = requiredInstant("updated_at"),
    )
