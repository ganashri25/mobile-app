package com.familygrid.model

import kotlinx.serialization.Serializable

@Serializable
data class ApiError(
    val code: String,
    val message: String,
)

@Serializable
data class UserProfile(
    val id: Long,
    val email: String,
    val displayName: String,
    val createdAt: String,
    val updatedAt: String,
)

@Serializable
data class RegisterRequest(
    val email: String,
    val displayName: String,
    val password: String,
)

@Serializable
data class LoginRequest(
    val email: String,
    val password: String,
)

@Serializable
data class ForgotPasswordRequest(val email: String)

@Serializable
data class ResetPasswordRequest(
    val token: String,
    val newPassword: String,
)

@Serializable
data class MessageResponse(val message: String)

@Serializable
data class AuthResponse(
    val accessToken: String,
    val tokenType: String = "Bearer",
    val expiresIn: Long,
    val user: UserProfile,
)

@Serializable
data class UpdateProfileRequest(val displayName: String)

@Serializable
data class ChangePasswordRequest(
    val currentPassword: String,
    val newPassword: String,
)

@Serializable
data class UserSettingsDto(
    val notificationsEnabled: Boolean = true,
    val emailNotifications: Boolean = true,
    val measurementUnit: String = "cm",
    val themeMode: String = "system",
    val updatedAt: String? = null,
)

@Serializable
data class UpdateUserSettingsRequest(
    val notificationsEnabled: Boolean? = null,
    val emailNotifications: Boolean? = null,
    val measurementUnit: String? = null,
    val themeMode: String? = null,
)

@Serializable
data class FamilyDto(
    val id: Long,
    val name: String,
    val createdAt: String,
    val updatedAt: String,
    val membershipRole: String,
)

@Serializable
data class CreateFamilyRequest(val name: String)

@Serializable
data class UpdateFamilyRequest(val name: String)

@Serializable
data class FamilyMemberDto(
    val id: Long,
    val familyId: Long,
    val name: String,
    val relationship: String,
    val userId: Long?,
    val membershipRole: String,
    val createdAt: String,
    val updatedAt: String,
)

@Serializable
data class CreateFamilyMemberRequest(
    val name: String,
    val relationship: String,
)

@Serializable
data class UpdateFamilyMemberRequest(
    val name: String? = null,
    val relationship: String? = null,
)

@Serializable
data class MeasurementDto(
    val id: Long,
    val familyMemberId: Long,
    val measurementType: String,
    val value: Double,
    val unit: String,
    val measuredAt: String,
    val note: String?,
    val createdAt: String,
    val updatedAt: String,
)

@Serializable
data class MeasurementRequest(
    val measurementType: String,
    val value: Double,
    val unit: String,
    val measuredAt: String? = null,
    val note: String? = null,
)

@Serializable
data class UpdateMeasurementRequest(
    val measurementType: String? = null,
    val value: Double? = null,
    val unit: String? = null,
    val measuredAt: String? = null,
    val note: String? = null,
)

@Serializable
data class FamilyMemberSizeDto(
    val id: Long,
    val familyMemberId: Long,
    val brandId: Long,
    val brandName: String,
    val category: String,
    val sizeSystem: String,
    val label: String,
    val createdAt: String,
    val updatedAt: String,
)

@Serializable
data class CreateFamilyMemberSizeRequest(
    val brandId: Long,
    val category: String,
    val sizeSystem: String,
    val label: String,
)

@Serializable
data class UpdateFamilyMemberSizeRequest(
    val brandId: Long? = null,
    val category: String? = null,
    val sizeSystem: String? = null,
    val label: String? = null,
)

@Serializable
data class BrandDto(
    val id: Long,
    val name: String,
    val websiteUrl: String?,
    val createdAt: String,
    val updatedAt: String,
)

@Serializable
data class BrandRequest(
    val name: String,
    val websiteUrl: String? = null,
)

@Serializable
data class UpdateBrandRequest(
    val name: String? = null,
    val websiteUrl: String? = null,
)

@Serializable
data class SizeDto(
    val id: Long,
    val brandId: Long,
    val category: String,
    val sizeSystem: String,
    val label: String,
    val sortOrder: Int,
    val createdAt: String,
    val updatedAt: String,
)

@Serializable
data class SizeRequest(
    val category: String = "clothing",
    val sizeSystem: String = "standard",
    val label: String,
    val sortOrder: Int = 0,
)

@Serializable
data class UpdateSizeRequest(
    val category: String? = null,
    val sizeSystem: String? = null,
    val label: String? = null,
    val sortOrder: Int? = null,
)

@Serializable
data class PurchaseDto(
    val id: Long,
    val familyMemberId: Long,
    val sizeId: Long,
    val productName: String,
    val purchasedOn: String,
    val price: Double?,
    val currencyCode: String,
    val externalReference: String?,
    val createdAt: String,
    val updatedAt: String,
)

@Serializable
data class PurchaseRequest(
    val familyMemberId: Long,
    val sizeId: Long,
    val productName: String,
    val purchasedOn: String? = null,
    val price: Double? = null,
    val currencyCode: String = "USD",
    val externalReference: String? = null,
)

@Serializable
data class UpdatePurchaseRequest(
    val familyMemberId: Long? = null,
    val sizeId: Long? = null,
    val productName: String? = null,
    val purchasedOn: String? = null,
    val price: Double? = null,
    val currencyCode: String? = null,
    val externalReference: String? = null,
)

@Serializable
data class NoteDto(
    val id: Long,
    val familyId: Long,
    val authorUserId: Long?,
    val familyMemberId: Long?,
    val purchaseId: Long?,
    val measurementId: Long?,
    val body: String,
    val createdAt: String,
    val updatedAt: String,
)

@Serializable
data class NoteRequest(
    val body: String,
    val familyMemberId: Long? = null,
    val purchaseId: Long? = null,
    val measurementId: Long? = null,
)

@Serializable
data class UpdateNoteRequest(val body: String)
