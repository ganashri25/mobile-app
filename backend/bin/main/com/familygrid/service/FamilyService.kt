package com.familygrid.service

import com.familygrid.api.ApiException
import com.familygrid.api.forbidden
import com.familygrid.api.notFound
import com.familygrid.model.CreateFamilyMemberRequest
import com.familygrid.model.CreateFamilyRequest
import com.familygrid.model.FamilyDto
import com.familygrid.model.FamilyMemberDto
import com.familygrid.model.UpdateFamilyMemberRequest
import com.familygrid.model.UpdateFamilyRequest
import com.familygrid.persistence.FamilyRepository
import com.familygrid.persistence.UserRepository
import io.ktor.http.HttpStatusCode
import java.sql.SQLException

class FamilyService(
    private val families: FamilyRepository,
    private val users: UserRepository,
) {
    fun list(userId: Long): List<FamilyDto> = families.listForUser(userId)

    fun create(userId: Long, request: CreateFamilyRequest): FamilyDto {
        val name = validatedText(request.name, "name", 120)
        val profile = users.findById(userId) ?: notFound("User")
        return try {
            families.createForUser(name, userId, profile.displayName)
        } catch (failure: SQLException) {
            if (failure.sqlState == "23505") {
                throw ApiException(
                    HttpStatusCode.Conflict,
                    "family_name_taken",
                    "A family with that name already exists.",
                )
            }
            throw failure
        }
    }

    fun get(userId: Long, familyId: Long): FamilyDto {
        requireMembership(userId, familyId)
        return families.findForUser(familyId, userId) ?: notFound("Family")
    }

    fun update(userId: Long, familyId: Long, request: UpdateFamilyRequest): FamilyDto {
        requireOwner(userId, familyId)
        val name = validatedText(request.name, "name", 120)
        return try {
            families.update(familyId, name) ?: notFound("Family")
        } catch (failure: SQLException) {
            if (failure.sqlState == "23505") {
                throw ApiException(
                    HttpStatusCode.Conflict,
                    "family_name_taken",
                    "A family with that name already exists.",
                )
            }
            throw failure
        }
    }

    fun delete(userId: Long, familyId: Long) {
        requireOwner(userId, familyId)
        if (!families.delete(familyId)) notFound("Family")
    }

    fun members(
        userId: Long,
        familyId: Long,
        query: String? = null,
        relationship: String? = null,
    ): List<FamilyMemberDto> {
        requireMembership(userId, familyId)
        return families.listMembers(familyId, query, relationship)
    }

    fun member(userId: Long, familyId: Long, memberId: Long): FamilyMemberDto {
        requireMembership(userId, familyId)
        return families.member(familyId, memberId) ?: notFound("Family member")
    }

    fun addMember(
        userId: Long,
        familyId: Long,
        request: CreateFamilyMemberRequest,
    ): FamilyMemberDto {
        requireOwner(userId, familyId)
        val validRequest = CreateFamilyMemberRequest(
            name = validatedText(request.name, "name", 120),
            relationship = validatedText(request.relationship, "relationship", 80),
        )
        return families.createMember(familyId, validRequest) ?: notFound("Family")
    }

    fun updateMember(
        userId: Long,
        familyId: Long,
        memberId: Long,
        request: UpdateFamilyMemberRequest,
    ): FamilyMemberDto {
        requireOwner(userId, familyId)
        if (request.name == null && request.relationship == null) {
            throw ApiException(
                HttpStatusCode.BadRequest,
                "empty_update",
                "At least one member field must be provided.",
            )
        }
        val name = request.name?.let { validatedText(it, "name", 120) }
        val relationship =
            request.relationship?.let { validatedText(it, "relationship", 80) }
        return families.updateMember(familyId, memberId, name, relationship)
            ?: notFound("Family member")
    }

    fun removeMember(userId: Long, familyId: Long, memberId: Long) {
        requireOwner(userId, familyId)
        if (!families.deleteMember(familyId, memberId)) notFound("Family member")
    }

    fun requireMembership(userId: Long, familyId: Long): String =
        families.membershipRole(familyId, userId) ?: notFound("Family")

    fun requireOwner(userId: Long, familyId: Long) {
        if (requireMembership(userId, familyId) != "owner") forbidden()
    }
}
