package com.familygrid.persistence

import com.familygrid.model.BrandDto
import com.familygrid.model.BrandRequest
import com.familygrid.model.SizeDto
import com.familygrid.model.SizeRequest
import java.sql.Connection
import javax.sql.DataSource

enum class BrandDeleteResult {
    DELETED,
    NOT_FOUND,
    PURCHASES_EXIST,
}

class CatalogRepository(private val dataSource: DataSource) {
    fun listBrands(query: String? = null): List<BrandDto> = dataSource.read { connection ->
        val sql = if (!query.isNullOrBlank()) {
            """
            SELECT id, name, website_url, created_at, updated_at
            FROM brands
            WHERE name ILIKE ? ESCAPE '\'
               OR COALESCE(website_url, '') ILIKE ? ESCAPE '\'
            ORDER BY lower(name), id
            """.trimIndent()
        } else {
            """
            SELECT id, name, website_url, created_at, updated_at
            FROM brands ORDER BY lower(name), id
            """.trimIndent()
        }
        connection.prepareStatement(sql).use { statement ->
            if (!query.isNullOrBlank()) {
                val pattern = catalogLikePattern(query)
                statement.setString(1, pattern)
                statement.setString(2, pattern)
            }
            statement.executeQuery().use { result ->
                buildList {
                    while (result.next()) add(result.toBrandDto())
                }
            }
        }
    }

    fun brand(brandId: Long): BrandDto? = dataSource.read { connection ->
        connection.prepareStatement(
            """
            SELECT id, name, website_url, created_at, updated_at
            FROM brands WHERE id = ?
            """.trimIndent(),
        ).use { statement ->
            statement.setLong(1, brandId)
            statement.executeQuery().use { result ->
                if (result.next()) result.toBrandDto() else null
            }
        }
    }

    fun createBrand(request: BrandRequest): BrandDto = dataSource.read { connection ->
        connection.prepareStatement(
            """
            INSERT INTO brands (name, website_url)
            VALUES (?, ?)
            RETURNING id, name, website_url, created_at, updated_at
            """.trimIndent(),
        ).use { statement ->
            statement.setString(1, request.name)
            statement.setString(2, request.websiteUrl)
            statement.executeQuery().use { result ->
                check(result.next()) { "Brand insert did not return a row." }
                result.toBrandDto()
            }
        }
    }

    fun updateBrand(
        brandId: Long,
        name: String?,
        websiteUrl: String?,
    ): BrandDto? = dataSource.read { connection ->
        connection.prepareStatement(
            """
            UPDATE brands
            SET name = COALESCE(?, name),
                website_url = COALESCE(?, website_url)
            WHERE id = ?
            RETURNING id, name, website_url, created_at, updated_at
            """.trimIndent(),
        ).use { statement ->
            statement.setString(1, name)
            statement.setString(2, websiteUrl)
            statement.setLong(3, brandId)
            statement.executeQuery().use { result ->
                if (result.next()) result.toBrandDto() else null
            }
        }
    }

    fun deleteBrand(brandId: Long): BrandDeleteResult = dataSource.transaction { connection ->
        val exists = connection.prepareStatement(
            "SELECT id FROM brands WHERE id = ? FOR UPDATE",
        ).use { statement ->
            statement.setLong(1, brandId)
            statement.executeQuery().use { result -> result.next() }
        }
        if (!exists) return@transaction BrandDeleteResult.NOT_FOUND

        val purchasesExist = connection.prepareStatement(
            """
            SELECT EXISTS (
                SELECT 1
                FROM purchases p
                JOIN sizes s ON s.id = p.size_id
                WHERE s.brand_id = ?
            )
            """.trimIndent(),
        ).use { statement ->
            statement.setLong(1, brandId)
            statement.executeQuery().use { result ->
                check(result.next()) { "Purchase existence query did not return a row." }
                result.getBoolean(1)
            }
        }
        if (purchasesExist) return@transaction BrandDeleteResult.PURCHASES_EXIST

        connection.deleteByBrand("DELETE FROM family_member_sizes WHERE brand_id = ?", brandId)
        connection.deleteByBrand("DELETE FROM sizes WHERE brand_id = ?", brandId)
        connection.deleteByBrand("DELETE FROM brands WHERE id = ?", brandId)
        BrandDeleteResult.DELETED
    }

    fun listSizes(
        brandId: Long,
        query: String? = null,
        category: String? = null,
        sizeSystem: String? = null,
    ): List<SizeDto> = dataSource.read { connection ->
        val conditions = mutableListOf("brand_id = ?")
        val params = mutableListOf<Any>(brandId)
        if (!query.isNullOrBlank()) {
            val pattern = catalogLikePattern(query)
            conditions += "(label ILIKE ? ESCAPE '\\' OR category ILIKE ? ESCAPE '\\' OR size_system ILIKE ? ESCAPE '\\')"
            params += pattern
            params += pattern
            params += pattern
        }
        if (!category.isNullOrBlank()) {
            conditions += "lower(category) = lower(?)"
            params += category.trim()
        }
        if (!sizeSystem.isNullOrBlank()) {
            conditions += "lower(size_system) = lower(?)"
            params += sizeSystem.trim()
        }
        val sql = """
            SELECT id, brand_id, category, size_system, label, sort_order,
                   created_at, updated_at
            FROM sizes
            WHERE ${conditions.joinToString(" AND ")}
            ORDER BY category, sort_order, id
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
                    while (result.next()) add(result.toSizeDto())
                }
            }
        }
    }

    fun size(sizeId: Long): SizeDto? = dataSource.read { connection ->
        connection.prepareStatement(
            """
            SELECT id, brand_id, category, size_system, label, sort_order,
                   created_at, updated_at
            FROM sizes WHERE id = ?
            """.trimIndent(),
        ).use { statement ->
            statement.setLong(1, sizeId)
            statement.executeQuery().use { result ->
                if (result.next()) result.toSizeDto() else null
            }
        }
    }

    fun createSize(brandId: Long, request: SizeRequest): SizeDto =
        dataSource.read { connection ->
            connection.prepareStatement(
                """
                INSERT INTO sizes (brand_id, category, size_system, label, sort_order)
                VALUES (?, ?, ?, ?, ?)
                RETURNING id, brand_id, category, size_system, label, sort_order,
                          created_at, updated_at
                """.trimIndent(),
            ).use { statement ->
                statement.setLong(1, brandId)
                statement.setString(2, request.category)
                statement.setString(3, request.sizeSystem)
                statement.setString(4, request.label)
                statement.setInt(5, request.sortOrder)
                statement.executeQuery().use { result ->
                    check(result.next()) { "Size insert did not return a row." }
                    result.toSizeDto()
                }
            }
        }

    fun updateSize(
        sizeId: Long,
        request: com.familygrid.model.UpdateSizeRequest,
    ): SizeDto? = dataSource.read { connection ->
        connection.prepareStatement(
            """
            UPDATE sizes
            SET category = COALESCE(?, category),
                size_system = COALESCE(?, size_system),
                label = COALESCE(?, label),
                sort_order = COALESCE(?, sort_order)
            WHERE id = ?
            RETURNING id, brand_id, category, size_system, label, sort_order,
                      created_at, updated_at
            """.trimIndent(),
        ).use { statement ->
            statement.setString(1, request.category)
            statement.setString(2, request.sizeSystem)
            statement.setString(3, request.label)
            if (request.sortOrder == null) {
                statement.setNull(4, java.sql.Types.INTEGER)
            } else {
                statement.setInt(4, request.sortOrder)
            }
            statement.setLong(5, sizeId)
            statement.executeQuery().use { result ->
                if (result.next()) result.toSizeDto() else null
            }
        }
    }

    fun deleteSize(sizeId: Long): Boolean = dataSource.read { connection ->
        connection.prepareStatement("DELETE FROM sizes WHERE id = ?").use { statement ->
            statement.setLong(1, sizeId)
            statement.executeUpdate() == 1
        }
    }
}

private fun catalogLikePattern(input: String): String {
    val escaped = input.trim()
        .replace("\\", "\\\\")
        .replace("%", "\\%")
        .replace("_", "\\_")
    return "%$escaped%"
}

private fun Connection.deleteByBrand(query: String, brandId: Long) {
    prepareStatement(query).use { statement ->
        statement.setLong(1, brandId)
        statement.executeUpdate()
    }
}

private fun java.sql.ResultSet.toBrandDto() =
    BrandDto(
        id = getLong("id"),
        name = getString("name"),
        websiteUrl = getString("website_url"),
        createdAt = requiredInstant("created_at"),
        updatedAt = requiredInstant("updated_at"),
    )

private fun java.sql.ResultSet.toSizeDto() =
    SizeDto(
        id = getLong("id"),
        brandId = getLong("brand_id"),
        category = getString("category"),
        sizeSystem = getString("size_system"),
        label = getString("label"),
        sortOrder = getInt("sort_order"),
        createdAt = requiredInstant("created_at"),
        updatedAt = requiredInstant("updated_at"),
    )
