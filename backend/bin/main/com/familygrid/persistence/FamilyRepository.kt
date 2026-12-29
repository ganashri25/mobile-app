package com.familygrid.persistence

import com.familygrid.model.CreateFamilyMemberRequest
import com.familygrid.model.FamilyDto
import com.familygrid.model.FamilyMemberDto
import java.sql.Connection
import javax.sql.DataSource

class FamilyRepository(private val dataSource: DataSource) {
    fun listForUser(userId: Long): List<FamilyDto> = dataSource.read { connection ->
        connection.prepareStatement(
            """
            SELECT f.id, f.name, f.created_at, f.updated_at, fm.membership_role
            FROM families f
            JOIN family_members fm ON fm.family_id = f.id
            WHERE fm.user_id = ?
            ORDER BY f.id
            """.trimIndent(),
        ).use { statement ->
            statement.setLong(1, userId)
            statement.executeQuery().use { result ->
                buildList {
                    while (result.next()) add(result.toFamilyDto())
                }
            }
        }
    }

    fun findForUser(familyId: Long, userId: Long): FamilyDto? =
        dataSource.read { connection ->
            connection.prepareStatement(
                """
                SELECT f.id, f.name, f.created_at, f.updated_at, fm.membership_role
                FROM families f
                JOIN family_members fm ON fm.family_id = f.id
                WHERE f.id = ? AND fm.user_id = ?
                """.trimIndent(),
            ).use { statement ->
                statement.setLong(1, familyId)
                statement.setLong(2, userId)
                statement.executeQuery().use { result ->
                    if (result.next()) result.toFamilyDto() else null
                }
            }
        }

    fun membershipRole(familyId: Long, userId: Long): String? =
        dataSource.read { connection ->
            connection.prepareStatement(
                """
                SELECT membership_role
                FROM family_members
                WHERE family_id = ? AND user_id = ?
                """.trimIndent(),
            ).use { statement ->
                statement.setLong(1, familyId)
                statement.setLong(2, userId)
                statement.executeQuery().use { result ->
                    if (result.next()) result.getString("membership_role") else null
                }
            }
        }

    fun createForUser(name: String, userId: Long, displayName: String): FamilyDto =
        dataSource.transaction { connection ->
            connection.prepareStatement(
                """
                INSERT INTO families (name)
                VALUES (?)
                RETURNING id, name, created_at, updated_at
                """.trimIndent(),
            ).use { statement ->
                statement.setString(1, name)
                statement.executeQuery().use { result ->
                    check(result.next()) { "Family insert did not return a row." }
                    val family = result.toFamilyDto("owner")
                    connection.prepareStatement(
                        """
                        INSERT INTO family_members
                            (family_id, name, relationship, user_id, membership_role)
                        VALUES (?, ?, 'Owner', ?, 'owner')
                        """.trimIndent(),
                    ).use { membership ->
                        membership.setLong(1, family.id)
                        membership.setString(2, displayName)
                        membership.setLong(3, userId)
                        membership.executeUpdate()
                    }
                    family
                }
            }
        }

    fun update(familyId: Long, name: String): FamilyDto? =
        dataSource.read { connection ->
            connection.prepareStatement(
                """
                UPDATE families
                SET name = ?
                WHERE id = ?
                RETURNING id, name, created_at, updated_at
                """.trimIndent(),
            ).use { statement ->
                statement.setString(1, name)
                statement.setLong(2, familyId)
                statement.executeQuery().use { result ->
                    if (result.next()) result.toFamilyDto("owner") else null
                }
            }
        }

    fun delete(familyId: Long): Boolean = dataSource.read { connection ->
        connection.prepareStatement("DELETE FROM families WHERE id = ?").use { statement ->
            statement.setLong(1, familyId)
            statement.executeUpdate() == 1
        }
    }

    fun listMembers(
        familyId: Long,
        query: String? = null,
        relationship: String? = null,
    ): List<FamilyMemberDto> =
        dataSource.read { connection ->
            val conditions = mutableListOf("family_id = ?")
            val params = mutableListOf<Any>(familyId)
            if (!query.isNullOrBlank()) {
                val pattern = likePattern(query)
                conditions += "(name ILIKE ? ESCAPE '\\' OR relationship ILIKE ? ESCAPE '\\')"
                params += pattern
                params += pattern
            }
            if (!relationship.isNullOrBlank()) {
                conditions += "lower(relationship) = lower(?)"
                params += relationship.trim()
            }
            val sql = """
                SELECT id, family_id, name, relationship, user_id, membership_role,
                       created_at, updated_at
                FROM family_members
                WHERE ${conditions.joinToString(" AND ")}
                ORDER BY id
            """.trimIndent()
            connection.prepareStatement(sql).use { statement ->
                params.forEachIndexed { index, value ->
                    when (value) {
                        is Long -> statement.setLong(index + 1, value)
                        is String -> statement.setString(index + 1, value)
                    }
                }
                statement.executeQuery().use { result ->
                    buildList {
                        while (result.next()) add(result.toFamilyMemberDto())
                    }
                }
            }
        }

    fun member(familyId: Long, memberId: Long): FamilyMemberDto? =
        dataSource.read { connection ->
            connection.findMember(familyId, memberId)
        }

    fun createMember(familyId: Long, request: CreateFamilyMemberRequest): FamilyMemberDto? =
        dataSource.read { connection ->
            connection.prepareStatement(
                """
                INSERT INTO family_members (family_id, name, relationship)
                VALUES (?, ?, ?)
                RETURNING id, family_id, name, relationship, user_id, membership_role,
                          created_at, updated_at
                """.trimIndent(),
            ).use { statement ->
                statement.setLong(1, familyId)
                statement.setString(2, request.name)
                statement.setString(3, request.relationship)
                statement.executeQuery().use { result ->
                    if (result.next()) result.toFamilyMemberDto() else null
                }
            }
        }

    fun updateMember(
        familyId: Long,
        memberId: Long,
        name: String?,
        relationship: String?,
    ): FamilyMemberDto? = dataSource.read { connection ->
        connection.prepareStatement(
            """
            UPDATE family_members
            SET name = COALESCE(?, name),
                relationship = COALESCE(?, relationship)
            WHERE family_id = ? AND id = ? AND membership_role <> 'owner'
            RETURNING id, family_id, name, relationship, user_id, membership_role,
                      created_at, updated_at
            """.trimIndent(),
        ).use { statement ->
            statement.setString(1, name)
            statement.setString(2, relationship)
            statement.setLong(3, familyId)
            statement.setLong(4, memberId)
            statement.executeQuery().use { result ->
                if (result.next()) result.toFamilyMemberDto() else null
            }
        }
    }

    fun deleteMember(familyId: Long, memberId: Long): Boolean =
        dataSource.read { connection ->
            connection.prepareStatement(
                """
                DELETE FROM family_members
                WHERE family_id = ? AND id = ? AND membership_role <> 'owner'
                """.trimIndent(),
            ).use { statement ->
                statement.setLong(1, familyId)
                statement.setLong(2, memberId)
                statement.executeUpdate() == 1
            }
        }

    private fun Connection.findMember(familyId: Long, memberId: Long): FamilyMemberDto? =
        prepareStatement(
            """
            SELECT id, family_id, name, relationship, user_id, membership_role,
                   created_at, updated_at
            FROM family_members
            WHERE family_id = ? AND id = ?
            """.trimIndent(),
        ).use { statement ->
            statement.setLong(1, familyId)
            statement.setLong(2, memberId)
            statement.executeQuery().use { result ->
                if (result.next()) result.toFamilyMemberDto() else null
            }
        }
}

private fun likePattern(input: String): String {
    val escaped = input.trim()
        .replace("\\", "\\\\")
        .replace("%", "\\%")
        .replace("_", "\\_")
    return "%$escaped%"
}

private fun java.sql.ResultSet.toFamilyDto(role: String? = null) =
    FamilyDto(
        id = getLong("id"),
        name = getString("name"),
        createdAt = requiredInstant("created_at"),
        updatedAt = requiredInstant("updated_at"),
        membershipRole = role ?: getString("membership_role"),
    )

private fun java.sql.ResultSet.toFamilyMemberDto() =
    FamilyMemberDto(
        id = getLong("id"),
        familyId = getLong("family_id"),
        name = getString("name"),
        relationship = getString("relationship"),
        userId = optionalLong("user_id"),
        membershipRole = getString("membership_role"),
        createdAt = requiredInstant("created_at"),
        updatedAt = requiredInstant("updated_at"),
    )
