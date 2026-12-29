package com.familygrid.service

import com.familygrid.api.ApiException
import com.familygrid.api.notFound
import com.familygrid.model.BrandDto
import com.familygrid.model.BrandRequest
import com.familygrid.model.SizeDto
import com.familygrid.model.SizeRequest
import com.familygrid.model.UpdateBrandRequest
import com.familygrid.model.UpdateSizeRequest
import com.familygrid.persistence.BrandDeleteResult
import com.familygrid.persistence.CatalogRepository
import io.ktor.http.HttpStatusCode
import java.sql.SQLException

class CatalogService(private val catalog: CatalogRepository) {
    fun brands(query: String? = null): List<BrandDto> = catalog.listBrands(query)

    fun brand(brandId: Long): BrandDto =
        catalog.brand(brandId) ?: notFound("Brand")

    fun createBrand(request: BrandRequest): BrandDto =
        try {
            catalog.createBrand(
                BrandRequest(
                    name = validatedText(request.name, "name", 120),
                    websiteUrl = websiteUrl(request.websiteUrl),
                ),
            )
        } catch (failure: SQLException) {
            if (failure.sqlState == "23505") brandNameConflict()
            throw failure
        }

    fun updateBrand(brandId: Long, request: UpdateBrandRequest): BrandDto {
        if (request.name == null && request.websiteUrl == null) {
            throw ApiException(
                HttpStatusCode.BadRequest,
                "empty_update",
                "At least one brand field must be provided.",
            )
        }
        val name = request.name?.let { validatedText(it, "name", 120) }
        val website = request.websiteUrl?.let(::websiteUrl)
        return try {
            catalog.updateBrand(brandId, name, website) ?: notFound("Brand")
        } catch (failure: SQLException) {
            if (failure.sqlState == "23505") brandNameConflict()
            throw failure
        }
    }

    fun deleteBrand(brandId: Long) {
        val result = try {
            catalog.deleteBrand(brandId)
        } catch (failure: SQLException) {
            if (failure.sqlState == "23503") brandPurchaseConflict()
            throw failure
        }
        when (result) {
            BrandDeleteResult.DELETED -> Unit
            BrandDeleteResult.NOT_FOUND -> notFound("Brand")
            BrandDeleteResult.PURCHASES_EXIST -> brandPurchaseConflict()
        }
    }

    fun sizes(
        brandId: Long,
        query: String? = null,
        category: String? = null,
        sizeSystem: String? = null,
    ): List<SizeDto> {
        brand(brandId)
        return catalog.listSizes(brandId, query, category, sizeSystem)
    }

    fun createSize(brandId: Long, request: SizeRequest): SizeDto {
        brand(brandId)
        return catalog.createSize(
            brandId,
            SizeRequest(
                category = validatedText(request.category, "category", 80),
                sizeSystem = validatedText(request.sizeSystem, "sizeSystem", 40),
                label = validatedText(request.label, "label", 40),
                sortOrder = validatedSortOrder(request.sortOrder),
            ),
        )
    }

    fun size(sizeId: Long): SizeDto =
        catalog.size(sizeId) ?: notFound("Size")

    fun updateSize(sizeId: Long, request: UpdateSizeRequest): SizeDto {
        size(sizeId)
        if (request.category == null && request.sizeSystem == null &&
            request.label == null && request.sortOrder == null
        ) {
            throw ApiException(
                HttpStatusCode.BadRequest,
                "empty_update",
                "At least one size field must be provided.",
            )
        }
        val normalized = UpdateSizeRequest(
            category = request.category?.let { validatedText(it, "category", 80) },
            sizeSystem = request.sizeSystem?.let { validatedText(it, "sizeSystem", 40) },
            label = request.label?.let { validatedText(it, "label", 40) },
            sortOrder = request.sortOrder?.let(::validatedSortOrder),
        )
        return catalog.updateSize(sizeId, normalized) ?: notFound("Size")
    }

    fun deleteSize(sizeId: Long) {
        if (!catalog.deleteSize(sizeId)) notFound("Size")
    }

    private fun validatedSortOrder(value: Int): Int {
        if (value !in 0..100_000) {
            throw ApiException(
                HttpStatusCode.BadRequest,
                "invalid_sort_order",
                "sortOrder must be between 0 and 100000.",
            )
        }
        return value
    }

    private fun brandNameConflict(): Nothing =
        throw ApiException(
            HttpStatusCode.Conflict,
            "brand_name_exists",
            "A brand with this name already exists.",
        )

    private fun brandPurchaseConflict(): Nothing =
        throw ApiException(
            HttpStatusCode.Conflict,
            "brand_has_purchases",
            "This brand cannot be deleted while its sizes are used in purchase history. No data was removed.",
        )
}
