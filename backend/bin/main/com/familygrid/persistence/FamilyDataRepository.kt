package com.familygrid.persistence

import com.familygrid.model.MeasurementDto
import com.familygrid.model.MeasurementRequest
import com.familygrid.model.CreateFamilyMemberSizeRequest
import com.familygrid.model.FamilyMemberSizeDto
import com.familygrid.model.NoteDto
import com.familygrid.model.NoteRequest
import com.familygrid.model.PurchaseDto
import com.familygrid.model.PurchaseRequest
import com.familygrid.model.UpdateFamilyMemberSizeRequest
import java.math.BigDecimal
import java.sql.Connection
import java.sql.Types
import javax.sql.DataSource

class FamilyDataRepository(private val dataSource: DataSource) {
    fun memberExists(familyId: Long, memberId: Long): Boolean =
        dataSource.read { connection ->
            connection.exists(
                "SELECT 1 FROM family_members WHERE family_id = ? AND id = ?",
                familyId,
                memberId,
            )
        }

    fun measurementExists(familyId: Long, measurementId: Long): Boolean =
        dataSource.read { connection ->
            connection.exists(
                """
                SELECT 1 FROM measurements m
                JOIN family_members fm ON fm.id = m.family_member_id
                WHERE fm.family_id = ? AND m.id = ?
                """.trimIndent(),
                familyId,
                measurementId,
            )
        }

    fun purchaseExists(familyId: Long, purchaseId: Long): Boolean =
        dataSource.read { connection ->
            connection.exists(
                """
                SELECT 1 FROM purchases p
                JOIN family_members fm ON fm.id = p.family_member_id
                WHERE fm.family_id = ? AND p.id = ?
                """.trimIndent(),
                familyId,
                purchaseId,
            )
        }

    fun listMeasurements(familyId: Long, memberId: Long): List<MeasurementDto> =
        dataSource.read { connection ->
            connection.prepareStatement(
                """
                SELECT m.id, m.family_member_id, m.measurement_type, m.value, m.unit,
                       m.measured_at, m.note, m.created_at, m.updated_at
                FROM measurements m
                JOIN family_members fm ON fm.id = m.family_member_id
                WHERE fm.family_id = ? AND fm.id = ?
                ORDER BY m.measured_at DESC, m.id DESC
                """.trimIndent(),
            ).use { statement ->
                statement.setLong(1, familyId)
                statement.setLong(2, memberId)
                statement.executeQuery().use { result ->
                    buildList {
                        while (result.next()) add(result.toMeasurementDto())
                    }
                }
            }
        }

    fun measurement(
        familyId: Long,
        memberId: Long,
        measurementId: Long,
    ): MeasurementDto? = dataSource.read { connection ->
        connection.findMeasurement(familyId, memberId, measurementId)
    }

    fun createMeasurement(
        memberId: Long,
        request: MeasurementRequest,
    ): MeasurementDto = dataSource.read { connection ->
        connection.prepareStatement(
            """
            INSERT INTO measurements
                (family_member_id, measurement_type, value, unit, measured_at, note)
            VALUES (?, ?, ?, ?, ?, ?)
            RETURNING id, family_member_id, measurement_type, value, unit,
                      measured_at, note, created_at, updated_at
            """.trimIndent(),
        ).use { statement ->
            statement.setLong(1, memberId)
            statement.setString(2, request.measurementType)
            statement.setBigDecimal(3, BigDecimal.valueOf(request.value))
            statement.setString(4, request.unit)
            statement.setTimestamp(5, request.measuredAt!!.toSqlTimestamp())
            statement.setString(6, request.note)
            statement.executeQuery().use { result ->
                check(result.next()) { "Measurement insert did not return a row." }
                result.toMeasurementDto()
            }
        }
    }

    fun updateMeasurement(
        familyId: Long,
        memberId: Long,
        measurementId: Long,
        request: com.familygrid.model.UpdateMeasurementRequest,
    ): MeasurementDto? = dataSource.read { connection ->
        connection.prepareStatement(
            """
            UPDATE measurements m
            SET measurement_type = COALESCE(?, m.measurement_type),
                value = COALESCE(?, m.value),
                unit = COALESCE(?, m.unit),
                measured_at = COALESCE(?, m.measured_at),
                note = COALESCE(?, m.note)
            FROM family_members fm
            WHERE fm.id = m.family_member_id
              AND fm.family_id = ?
              AND fm.id = ?
              AND m.id = ?
            RETURNING m.id, m.family_member_id, m.measurement_type, m.value, m.unit,
                      m.measured_at, m.note, m.created_at, m.updated_at
            """.trimIndent(),
        ).use { statement ->
            statement.setString(1, request.measurementType)
            if (request.value == null) {
                statement.setNull(2, Types.NUMERIC)
            } else {
                statement.setBigDecimal(2, BigDecimal.valueOf(request.value))
            }
            statement.setString(3, request.unit)
            if (request.measuredAt == null) {
                statement.setNull(4, Types.TIMESTAMP_WITH_TIMEZONE)
            } else {
                statement.setTimestamp(4, request.measuredAt.toSqlTimestamp())
            }
            statement.setString(5, request.note)
            statement.setLong(6, familyId)
            statement.setLong(7, memberId)
            statement.setLong(8, measurementId)
            statement.executeQuery().use { result ->
                if (result.next()) result.toMeasurementDto() else null
            }
        }
    }

    fun deleteMeasurement(familyId: Long, memberId: Long, measurementId: Long): Boolean =
        dataSource.read { connection ->
            connection.prepareStatement(
                """
                DELETE FROM measurements m
                USING family_members fm
                WHERE fm.id = m.family_member_id
                  AND fm.family_id = ? AND fm.id = ? AND m.id = ?
                """.trimIndent(),
            ).use { statement ->
                statement.setLong(1, familyId)
                statement.setLong(2, memberId)
                statement.setLong(3, measurementId)
                statement.executeUpdate() == 1
            }
        }

    fun listMemberSizes(familyId: Long, memberId: Long): List<FamilyMemberSizeDto> =
        dataSource.read { connection ->
            connection.prepareStatement(
                """
                SELECT fms.id, fms.family_member_id, fms.brand_id, b.name AS brand_name,
                       fms.category, fms.size_system, fms.label,
                       fms.created_at, fms.updated_at
                FROM family_member_sizes fms
                JOIN family_members fm ON fm.id = fms.family_member_id
                JOIN brands b ON b.id = fms.brand_id
                WHERE fm.family_id = ? AND fm.id = ?
                ORDER BY lower(b.name), fms.category, fms.size_system, fms.id
                """.trimIndent(),
            ).use { statement ->
                statement.setLong(1, familyId)
                statement.setLong(2, memberId)
                statement.executeQuery().use { result ->
                    buildList {
                        while (result.next()) add(result.toFamilyMemberSizeDto())
                    }
                }
            }
        }

    fun memberSize(
        familyId: Long,
        memberId: Long,
        memberSizeId: Long,
    ): FamilyMemberSizeDto? = dataSource.read { connection ->
        connection.findMemberSize(familyId, memberId, memberSizeId)
    }

    fun createMemberSize(
        familyId: Long,
        memberId: Long,
        request: CreateFamilyMemberSizeRequest,
    ): FamilyMemberSizeDto? = dataSource.read { connection ->
        val id = connection.prepareStatement(
            """
            INSERT INTO family_member_sizes
                (family_member_id, brand_id, category, size_system, label)
            VALUES (?, ?, ?, ?, ?)
            RETURNING id
            """.trimIndent(),
        ).use { statement ->
            statement.setLong(1, memberId)
            statement.setLong(2, request.brandId)
            statement.setString(3, request.category)
            statement.setString(4, request.sizeSystem)
            statement.setString(5, request.label)
            statement.executeQuery().use { result ->
                if (result.next()) result.getLong("id") else null
            }
        }
        id?.let { connection.findMemberSize(familyId, memberId, it) }
    }

    fun updateMemberSize(
        familyId: Long,
        memberId: Long,
        memberSizeId: Long,
        request: UpdateFamilyMemberSizeRequest,
    ): FamilyMemberSizeDto? = dataSource.read { connection ->
        val id = connection.prepareStatement(
            """
            UPDATE family_member_sizes fms
            SET brand_id = COALESCE(?, fms.brand_id),
                category = COALESCE(?, fms.category),
                size_system = COALESCE(?, fms.size_system),
                label = COALESCE(?, fms.label)
            FROM family_members fm
            WHERE fm.id = fms.family_member_id
              AND fm.family_id = ? AND fm.id = ? AND fms.id = ?
            RETURNING fms.id
            """.trimIndent(),
        ).use { statement ->
            statement.setNullableLong(1, request.brandId)
            statement.setString(2, request.category)
            statement.setString(3, request.sizeSystem)
            statement.setString(4, request.label)
            statement.setLong(5, familyId)
            statement.setLong(6, memberId)
            statement.setLong(7, memberSizeId)
            statement.executeQuery().use { result ->
                if (result.next()) result.getLong("id") else null
            }
        }
        id?.let { connection.findMemberSize(familyId, memberId, it) }
    }

    fun deleteMemberSize(
        familyId: Long,
        memberId: Long,
        memberSizeId: Long,
    ): Boolean = dataSource.read { connection ->
        connection.prepareStatement(
            """
            DELETE FROM family_member_sizes fms
            USING family_members fm
            WHERE fm.id = fms.family_member_id
              AND fm.family_id = ? AND fm.id = ? AND fms.id = ?
            """.trimIndent(),
        ).use { statement ->
            statement.setLong(1, familyId)
            statement.setLong(2, memberId)
            statement.setLong(3, memberSizeId)
            statement.executeUpdate() == 1
        }
    }

    fun listPurchases(
        familyId: Long,
        query: String? = null,
        memberId: Long? = null,
        brandId: Long? = null,
    ): List<PurchaseDto> = dataSource.read { connection ->
        val conditions = mutableListOf("fm.family_id = ?")
        val params = mutableListOf<Any>(familyId)
        if (memberId != null) {
            conditions += "p.family_member_id = ?"
            params += memberId
        }
        if (brandId != null) {
            conditions += "s.brand_id = ?"
            params += brandId
        }
        if (!query.isNullOrBlank()) {
            val pattern = dataLikePattern(query)
            conditions += "(p.product_name ILIKE ? ESCAPE '\\' OR fm.name ILIKE ? ESCAPE '\\' OR b.name ILIKE ? ESCAPE '\\' OR s.label ILIKE ? ESCAPE '\\')"
            params += pattern
            params += pattern
            params += pattern
            params += pattern
        }
        val sql = """
            SELECT p.id, p.family_member_id, p.size_id, p.product_name, p.purchased_on,
                   p.price, p.currency_code, p.external_reference, p.created_at, p.updated_at
            FROM purchases p
            JOIN family_members fm ON fm.id = p.family_member_id
            JOIN sizes s ON s.id = p.size_id
            JOIN brands b ON b.id = s.brand_id
            WHERE ${conditions.joinToString(" AND ")}
            ORDER BY p.purchased_on DESC, p.id DESC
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
                    while (result.next()) add(result.toPurchaseDto())
                }
            }
        }
    }

    fun purchase(familyId: Long, purchaseId: Long): PurchaseDto? =
        dataSource.read { connection ->
            connection.findPurchase(familyId, purchaseId)
        }

    fun createPurchase(request: PurchaseRequest): PurchaseDto = dataSource.read { connection ->
        connection.prepareStatement(
            """
            INSERT INTO purchases
                (family_member_id, size_id, product_name, purchased_on, price,
                 currency_code, external_reference)
            VALUES (?, ?, ?, ?, ?, ?, ?)
            RETURNING id, family_member_id, size_id, product_name, purchased_on,
                      price, currency_code, external_reference, created_at, updated_at
            """.trimIndent(),
        ).use { statement ->
            statement.setLong(1, request.familyMemberId)
            statement.setLong(2, request.sizeId)
            statement.setString(3, request.productName)
            statement.setDate(4, request.purchasedOn!!.toSqlDate())
            if (request.price == null) {
                statement.setNull(5, Types.NUMERIC)
            } else {
                statement.setBigDecimal(5, BigDecimal.valueOf(request.price))
            }
            statement.setString(6, request.currencyCode)
            statement.setString(7, request.externalReference)
            statement.executeQuery().use { result ->
                check(result.next()) { "Purchase insert did not return a row." }
                result.toPurchaseDto()
            }
        }
    }

    fun updatePurchase(
        familyId: Long,
        purchaseId: Long,
        request: PurchaseRequest,
    ): PurchaseDto? = dataSource.read { connection ->
        connection.prepareStatement(
            """
            UPDATE purchases p
            SET family_member_id = ?,
                size_id = ?,
                product_name = ?,
                purchased_on = ?,
                price = ?,
                currency_code = ?,
                external_reference = ?
            FROM family_members fm
            WHERE fm.id = p.family_member_id
              AND fm.family_id = ? AND p.id = ?
            RETURNING p.id, p.family_member_id, p.size_id, p.product_name,
                      p.purchased_on, p.price, p.currency_code, p.external_reference,
                      p.created_at, p.updated_at
            """.trimIndent(),
        ).use { statement ->
            statement.setLong(1, request.familyMemberId)
            statement.setLong(2, request.sizeId)
            statement.setString(3, request.productName)
            statement.setDate(4, request.purchasedOn!!.toSqlDate())
            if (request.price == null) {
                statement.setNull(5, Types.NUMERIC)
            } else {
                statement.setBigDecimal(5, BigDecimal.valueOf(request.price))
            }
            statement.setString(6, request.currencyCode)
            statement.setString(7, request.externalReference)
            statement.setLong(8, familyId)
            statement.setLong(9, purchaseId)
            statement.executeQuery().use { result ->
                if (result.next()) result.toPurchaseDto() else null
            }
        }
    }

    fun deletePurchase(familyId: Long, purchaseId: Long): Boolean =
        dataSource.transaction { connection ->
            connection.prepareStatement(
                """
                DELETE FROM notes n
                USING purchases p, family_members fm
                WHERE n.purchase_id = p.id
                  AND fm.id = p.family_member_id
                  AND fm.family_id = ? AND n.family_id = ? AND p.id = ?
                """.trimIndent(),
            ).use { statement ->
                statement.setLong(1, familyId)
                statement.setLong(2, familyId)
                statement.setLong(3, purchaseId)
                statement.executeUpdate()
            }
            connection.prepareStatement(
                """
                DELETE FROM purchases p
                USING family_members fm
                WHERE fm.id = p.family_member_id
                  AND fm.family_id = ? AND p.id = ?
                """.trimIndent(),
            ).use { statement ->
                statement.setLong(1, familyId)
                statement.setLong(2, purchaseId)
                statement.executeUpdate() == 1
            }
        }

    fun listNotes(familyId: Long): List<NoteDto> = dataSource.read { connection ->
        connection.prepareStatement(
            """
            SELECT id, family_id, author_user_id, family_member_id, purchase_id,
                   measurement_id, body, created_at, updated_at
            FROM notes WHERE family_id = ?
            ORDER BY created_at DESC, id DESC
            """.trimIndent(),
        ).use { statement ->
            statement.setLong(1, familyId)
            statement.executeQuery().use { result ->
                buildList {
                    while (result.next()) add(result.toNoteDto())
                }
            }
        }
    }

    fun listNotesForMember(familyId: Long, memberId: Long): List<NoteDto> =
        dataSource.read { connection ->
            connection.prepareStatement(
                """
                SELECT id, family_id, author_user_id, family_member_id, purchase_id,
                       measurement_id, body, created_at, updated_at
                FROM notes
                WHERE family_id = ? AND family_member_id = ?
                ORDER BY updated_at DESC, id DESC
                """.trimIndent(),
            ).use { statement ->
                statement.setLong(1, familyId)
                statement.setLong(2, memberId)
                statement.executeQuery().use { result ->
                    buildList {
                        while (result.next()) add(result.toNoteDto())
                    }
                }
            }
        }

    fun note(familyId: Long, noteId: Long): NoteDto? = dataSource.read { connection ->
        connection.prepareStatement(
            """
            SELECT id, family_id, author_user_id, family_member_id, purchase_id,
                   measurement_id, body, created_at, updated_at
            FROM notes WHERE family_id = ? AND id = ?
            """.trimIndent(),
        ).use { statement ->
            statement.setLong(1, familyId)
            statement.setLong(2, noteId)
            statement.executeQuery().use { result ->
                if (result.next()) result.toNoteDto() else null
            }
        }
    }

    fun createNote(
        familyId: Long,
        authorUserId: Long,
        request: NoteRequest,
    ): NoteDto? = dataSource.read { connection ->
        connection.prepareStatement(
            """
            WITH note_target AS (
                SELECT ?::BIGINT AS family_member_id,
                       ?::BIGINT AS purchase_id,
                       ?::BIGINT AS measurement_id
            )
            INSERT INTO notes
                (family_id, author_user_id, family_member_id, purchase_id, measurement_id, body)
            SELECT ?, ?, family_member_id, purchase_id, measurement_id, ?
            FROM note_target
            WHERE (family_member_id IS NULL OR EXISTS (
                    SELECT 1 FROM family_members
                    WHERE id = note_target.family_member_id AND family_id = ?
                ))
              AND (purchase_id IS NULL OR EXISTS (
                    SELECT 1 FROM purchases p
                    JOIN family_members fm ON fm.id = p.family_member_id
                    WHERE p.id = note_target.purchase_id AND fm.family_id = ?
                ))
              AND (measurement_id IS NULL OR EXISTS (
                    SELECT 1 FROM measurements m
                    JOIN family_members fm ON fm.id = m.family_member_id
                    WHERE m.id = note_target.measurement_id AND fm.family_id = ?
                ))
            RETURNING id, family_id, author_user_id, family_member_id, purchase_id,
                      measurement_id, body, created_at, updated_at
            """.trimIndent(),
        ).use { statement ->
            statement.setNullableLong(1, request.familyMemberId)
            statement.setNullableLong(2, request.purchaseId)
            statement.setNullableLong(3, request.measurementId)
            statement.setLong(4, familyId)
            statement.setLong(5, authorUserId)
            statement.setString(6, request.body)
            statement.setLong(7, familyId)
            statement.setLong(8, familyId)
            statement.setLong(9, familyId)
            statement.executeQuery().use { result ->
                if (result.next()) result.toNoteDto() else null
            }
        }
    }

    fun updateNote(familyId: Long, noteId: Long, body: String): NoteDto? =
        dataSource.read { connection ->
            connection.prepareStatement(
                """
                UPDATE notes
                SET body = ?
                WHERE family_id = ? AND id = ?
                RETURNING id, family_id, author_user_id, family_member_id, purchase_id,
                          measurement_id, body, created_at, updated_at
                """.trimIndent(),
            ).use { statement ->
                statement.setString(1, body)
                statement.setLong(2, familyId)
                statement.setLong(3, noteId)
                statement.executeQuery().use { result ->
                    if (result.next()) result.toNoteDto() else null
                }
            }
        }

    fun deleteNote(familyId: Long, noteId: Long): Boolean =
        dataSource.read { connection ->
            connection.prepareStatement("DELETE FROM notes WHERE family_id = ? AND id = ?").use { statement ->
                statement.setLong(1, familyId)
                statement.setLong(2, noteId)
                statement.executeUpdate() == 1
            }
        }

    private fun Connection.findMeasurement(
        familyId: Long,
        memberId: Long,
        measurementId: Long,
    ): MeasurementDto? =
        prepareStatement(
            """
            SELECT m.id, m.family_member_id, m.measurement_type, m.value, m.unit,
                   m.measured_at, m.note, m.created_at, m.updated_at
            FROM measurements m
            JOIN family_members fm ON fm.id = m.family_member_id
            WHERE fm.family_id = ? AND fm.id = ? AND m.id = ?
            """.trimIndent(),
        ).use { statement ->
            statement.setLong(1, familyId)
            statement.setLong(2, memberId)
            statement.setLong(3, measurementId)
            statement.executeQuery().use { result ->
                if (result.next()) result.toMeasurementDto() else null
            }
        }

    private fun Connection.findMemberSize(
        familyId: Long,
        memberId: Long,
        memberSizeId: Long,
    ): FamilyMemberSizeDto? =
        prepareStatement(
            """
            SELECT fms.id, fms.family_member_id, fms.brand_id, b.name AS brand_name,
                   fms.category, fms.size_system, fms.label,
                   fms.created_at, fms.updated_at
            FROM family_member_sizes fms
            JOIN family_members fm ON fm.id = fms.family_member_id
            JOIN brands b ON b.id = fms.brand_id
            WHERE fm.family_id = ? AND fm.id = ? AND fms.id = ?
            """.trimIndent(),
        ).use { statement ->
            statement.setLong(1, familyId)
            statement.setLong(2, memberId)
            statement.setLong(3, memberSizeId)
            statement.executeQuery().use { result ->
                if (result.next()) result.toFamilyMemberSizeDto() else null
            }
        }

    private fun Connection.findPurchase(familyId: Long, purchaseId: Long): PurchaseDto? =
        prepareStatement(
            """
            SELECT p.id, p.family_member_id, p.size_id, p.product_name, p.purchased_on,
                   p.price, p.currency_code, p.external_reference, p.created_at, p.updated_at
            FROM purchases p
            JOIN family_members fm ON fm.id = p.family_member_id
            WHERE fm.family_id = ? AND p.id = ?
            """.trimIndent(),
        ).use { statement ->
            statement.setLong(1, familyId)
            statement.setLong(2, purchaseId)
            statement.executeQuery().use { result ->
                if (result.next()) result.toPurchaseDto() else null
            }
        }
}

private fun dataLikePattern(input: String): String {
    val escaped = input.trim()
        .replace("\\", "\\\\")
        .replace("%", "\\%")
        .replace("_", "\\_")
    return "%$escaped%"
}

private fun Connection.exists(sql: String, firstId: Long, secondId: Long): Boolean =
    prepareStatement(sql).use { statement ->
        statement.setLong(1, firstId)
        statement.setLong(2, secondId)
        statement.executeQuery().use { it.next() }
    }

private fun java.sql.PreparedStatement.setNullableLong(index: Int, value: Long?) {
    if (value == null) setNull(index, Types.BIGINT) else setLong(index, value)
}

private fun java.sql.ResultSet.toMeasurementDto() =
    MeasurementDto(
        id = getLong("id"),
        familyMemberId = getLong("family_member_id"),
        measurementType = getString("measurement_type"),
        value = getBigDecimal("value").toDouble(),
        unit = getString("unit"),
        measuredAt = requiredInstant("measured_at"),
        note = getString("note"),
        createdAt = requiredInstant("created_at"),
        updatedAt = requiredInstant("updated_at"),
    )

private fun java.sql.ResultSet.toFamilyMemberSizeDto() =
    FamilyMemberSizeDto(
        id = getLong("id"),
        familyMemberId = getLong("family_member_id"),
        brandId = getLong("brand_id"),
        brandName = getString("brand_name"),
        category = getString("category"),
        sizeSystem = getString("size_system"),
        label = getString("label"),
        createdAt = requiredInstant("created_at"),
        updatedAt = requiredInstant("updated_at"),
    )

private fun java.sql.ResultSet.toPurchaseDto() =
    PurchaseDto(
        id = getLong("id"),
        familyMemberId = getLong("family_member_id"),
        sizeId = getLong("size_id"),
        productName = getString("product_name"),
        purchasedOn = getDate("purchased_on").toLocalDate().toString(),
        price = optionalDouble("price"),
        currencyCode = getString("currency_code").trim(),
        externalReference = getString("external_reference"),
        createdAt = requiredInstant("created_at"),
        updatedAt = requiredInstant("updated_at"),
    )

private fun java.sql.ResultSet.toNoteDto() =
    NoteDto(
        id = getLong("id"),
        familyId = getLong("family_id"),
        authorUserId = optionalLong("author_user_id"),
        familyMemberId = optionalLong("family_member_id"),
        purchaseId = optionalLong("purchase_id"),
        measurementId = optionalLong("measurement_id"),
        body = getString("body"),
        createdAt = requiredInstant("created_at"),
        updatedAt = requiredInstant("updated_at"),
    )
