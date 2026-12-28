package com.familygrid.service

import com.familygrid.api.ApiException
import com.familygrid.api.notFound
import com.familygrid.model.MeasurementDto
import com.familygrid.model.MeasurementRequest
import com.familygrid.model.NoteDto
import com.familygrid.model.NoteRequest
import com.familygrid.model.PurchaseDto
import com.familygrid.model.PurchaseRequest
import com.familygrid.model.UpdateMeasurementRequest
import com.familygrid.model.UpdateNoteRequest
import com.familygrid.model.UpdatePurchaseRequest
import com.familygrid.persistence.CatalogRepository
import com.familygrid.persistence.FamilyDataRepository
import com.familygrid.persistence.FamilyRepository
import io.ktor.http.HttpStatusCode
import java.math.BigDecimal
import java.math.RoundingMode

class FamilyDataService(
    private val families: FamilyRepository,
    private val catalog: CatalogRepository,
    private val data: FamilyDataRepository,
) {
    fun measurements(
        userId: Long,
        familyId: Long,
        memberId: Long,
    ): List<MeasurementDto> {
        ensureMember(userId, familyId, memberId)
        return data.listMeasurements(familyId, memberId)
    }

    fun measurement(
        userId: Long,
        familyId: Long,
        memberId: Long,
        measurementId: Long,
    ): MeasurementDto {
        ensureMember(userId, familyId, memberId)
        return data.measurement(familyId, memberId, measurementId)
            ?: notFound("Measurement")
    }

    fun createMeasurement(
        userId: Long,
        familyId: Long,
        memberId: Long,
        request: MeasurementRequest,
    ): MeasurementDto {
        ensureMember(userId, familyId, memberId)
        return data.createMeasurement(
            memberId,
            MeasurementRequest(
                measurementType = validatedText(request.measurementType, "measurementType", 80),
                value = validatedMeasurementValue(request.value),
                unit = validatedText(request.unit, "unit", 24),
                measuredAt = validatedInstant(request.measuredAt, "measuredAt"),
                note = request.note?.let { validatedText(it, "note", 2000) },
            ),
        )
    }

    fun updateMeasurement(
        userId: Long,
        familyId: Long,
        memberId: Long,
        measurementId: Long,
        request: UpdateMeasurementRequest,
    ): MeasurementDto {
        ensureMember(userId, familyId, memberId)
        if (request.measurementType == null && request.value == null &&
            request.unit == null && request.measuredAt == null && request.note == null
        ) {
            emptyUpdate()
        }
        val update = UpdateMeasurementRequest(
            measurementType = request.measurementType?.let {
                validatedText(it, "measurementType", 80)
            },
            value = request.value?.let(::validatedMeasurementValue),
            unit = request.unit?.let { validatedText(it, "unit", 24) },
            measuredAt = request.measuredAt?.let { validatedInstant(it, "measuredAt") },
            note = request.note?.let { validatedText(it, "note", 2000) },
        )
        return data.updateMeasurement(familyId, memberId, measurementId, update)
            ?: notFound("Measurement")
    }

    fun deleteMeasurement(userId: Long, familyId: Long, memberId: Long, measurementId: Long) {
        ensureMember(userId, familyId, memberId)
        if (!data.deleteMeasurement(familyId, memberId, measurementId)) {
            notFound("Measurement")
        }
    }

    fun purchases(userId: Long, familyId: Long): List<PurchaseDto> {
        ensureFamily(userId, familyId)
        return data.listPurchases(familyId)
    }

    fun purchase(userId: Long, familyId: Long, purchaseId: Long): PurchaseDto {
        ensureFamily(userId, familyId)
        return data.purchase(familyId, purchaseId) ?: notFound("Purchase")
    }

    fun createPurchase(
        userId: Long,
        familyId: Long,
        request: PurchaseRequest,
    ): PurchaseDto {
        validatePurchaseMember(userId, familyId, request.familyMemberId)
        ensureSize(request.sizeId)
        return data.createPurchase(request.normalized())
    }

    fun updatePurchase(
        userId: Long,
        familyId: Long,
        purchaseId: Long,
        request: UpdatePurchaseRequest,
    ): PurchaseDto {
        ensureFamily(userId, familyId)
        val current = data.purchase(familyId, purchaseId) ?: notFound("Purchase")
        val merged = PurchaseRequest(
            familyMemberId = request.familyMemberId ?: current.familyMemberId,
            sizeId = request.sizeId ?: current.sizeId,
            productName = request.productName ?: current.productName,
            purchasedOn = request.purchasedOn ?: current.purchasedOn,
            price = request.price ?: current.price,
            currencyCode = request.currencyCode ?: current.currencyCode,
            externalReference = request.externalReference ?: current.externalReference,
        ).normalized()
        validatePurchaseMember(userId, familyId, merged.familyMemberId)
        ensureSize(merged.sizeId)
        return data.updatePurchase(familyId, purchaseId, merged)
            ?: notFound("Purchase")
    }

    fun deletePurchase(userId: Long, familyId: Long, purchaseId: Long) {
        ensureFamily(userId, familyId)
        if (!data.deletePurchase(familyId, purchaseId)) notFound("Purchase")
    }

    fun notes(userId: Long, familyId: Long): List<NoteDto> {
        ensureFamily(userId, familyId)
        return data.listNotes(familyId)
    }

    fun note(userId: Long, familyId: Long, noteId: Long): NoteDto {
        ensureFamily(userId, familyId)
        return data.note(familyId, noteId) ?: notFound("Note")
    }

    fun createNote(
        userId: Long,
        familyId: Long,
        request: NoteRequest,
    ): NoteDto {
        ensureFamily(userId, familyId)
        val targetCount = listOf(
            request.familyMemberId,
            request.purchaseId,
            request.measurementId,
        ).count { it != null }
        if (targetCount > 1) {
            throw ApiException(
                HttpStatusCode.BadRequest,
                "invalid_note_target",
                "A note can be attached to at most one family member, purchase, or measurement.",
            )
        }
        request.familyMemberId?.let { ensureMember(userId, familyId, it) }
        request.purchaseId?.let {
            if (!data.purchaseExists(familyId, it)) notFound("Purchase")
        }
        request.measurementId?.let {
            if (!data.measurementExists(familyId, it)) notFound("Measurement")
        }
        return data.createNote(
            familyId,
            userId,
            NoteRequest(
                body = validatedText(request.body, "body", 10_000),
                familyMemberId = request.familyMemberId,
                purchaseId = request.purchaseId,
                measurementId = request.measurementId,
            ),
        ) ?: notFound("Note target")
    }

    fun updateNote(
        userId: Long,
        familyId: Long,
        noteId: Long,
        request: UpdateNoteRequest,
    ): NoteDto {
        ensureFamily(userId, familyId)
        return data.updateNote(
            familyId,
            noteId,
            validatedText(request.body, "body", 10_000),
        ) ?: notFound("Note")
    }

    fun deleteNote(userId: Long, familyId: Long, noteId: Long) {
        ensureFamily(userId, familyId)
        if (!data.deleteNote(familyId, noteId)) notFound("Note")
    }

    private fun ensureFamily(userId: Long, familyId: Long) {
        families.membershipRole(familyId, userId) ?: notFound("Family")
    }

    private fun ensureMember(userId: Long, familyId: Long, memberId: Long) {
        ensureFamily(userId, familyId)
        if (!data.memberExists(familyId, memberId)) notFound("Family member")
    }

    private fun validatePurchaseMember(userId: Long, familyId: Long, memberId: Long) {
        ensureMember(userId, familyId, memberId)
    }

    private fun ensureSize(sizeId: Long) {
        if (catalog.size(sizeId) == null) notFound("Size")
    }

    private fun PurchaseRequest.normalized(): PurchaseRequest {
        val productName = validatedText(productName, "productName", 200)
        val normalizedCurrency = currencyCode.uppercase()
        if (!CURRENCY_PATTERN.matches(normalizedCurrency)) {
            throw ApiException(
                HttpStatusCode.BadRequest,
                "invalid_currency",
                "currencyCode must be a three-letter ISO currency code.",
            )
        }
        val normalizedPrice = price?.let(::validatedPrice)
        val normalizedReference = externalReference?.let {
            validatedText(it, "externalReference", 200)
        }
        return PurchaseRequest(
            familyMemberId = familyMemberId,
            sizeId = sizeId,
            productName = productName,
            purchasedOn = validatedDate(purchasedOn, "purchasedOn"),
            price = normalizedPrice,
            currencyCode = normalizedCurrency,
            externalReference = normalizedReference,
        )
    }

    private fun validatedMeasurementValue(value: Double): Double {
        if (!value.isFinite() || value <= 0.0) {
            throw ApiException(
                HttpStatusCode.BadRequest,
                "invalid_measurement",
                "value must be greater than zero and less than 1000000000.",
            )
        }
        val rounded = BigDecimal.valueOf(value).setScale(3, RoundingMode.HALF_UP)
        if (rounded.signum() <= 0 || rounded >= BigDecimal("1000000000")) {
            throw ApiException(
                HttpStatusCode.BadRequest,
                "invalid_measurement",
                "value must be greater than zero and less than 1000000000.",
            )
        }
        return rounded.toDouble()
    }

    private fun validatedPrice(value: Double): Double {
        if (!value.isFinite() || value < 0.0) {
            throw ApiException(
                HttpStatusCode.BadRequest,
                "invalid_price",
                "price must be nonnegative and less than 10000000000.",
            )
        }
        val rounded = BigDecimal.valueOf(value).setScale(2, RoundingMode.HALF_UP)
        if (rounded >= BigDecimal("10000000000")) {
            throw ApiException(
                HttpStatusCode.BadRequest,
                "invalid_price",
                "price must be nonnegative and less than 10000000000.",
            )
        }
        return rounded.toDouble()
    }

    private fun emptyUpdate(): Nothing =
        throw ApiException(
            HttpStatusCode.BadRequest,
            "empty_update",
            "At least one measurement field must be provided.",
        )

    companion object {
        private val CURRENCY_PATTERN = Regex("^[A-Z]{3}$")
    }
}
