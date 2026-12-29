package com.familygrid.service

import com.familygrid.api.ApiException
import com.familygrid.api.conflict
import com.familygrid.api.unauthorized
import com.familygrid.model.AuthResponse
import com.familygrid.model.ChangePasswordRequest
import com.familygrid.model.ForgotPasswordRequest
import com.familygrid.model.LoginRequest
import com.familygrid.model.MessageResponse
import com.familygrid.model.RegisterRequest
import com.familygrid.model.ResetPasswordRequest
import com.familygrid.model.UpdateUserSettingsRequest
import com.familygrid.model.UserProfile
import com.familygrid.model.UserSettingsDto
import com.familygrid.persistence.AuthSessionRepository
import com.familygrid.persistence.PasswordResetRepository
import com.familygrid.persistence.UserRepository
import com.familygrid.security.JwtTokens
import com.familygrid.security.PasswordHasher
import com.familygrid.security.PasswordResetDeliveryException
import com.familygrid.security.PasswordResetSender
import io.ktor.http.HttpStatusCode
import java.security.MessageDigest
import java.security.SecureRandom
import java.nio.charset.StandardCharsets
import java.sql.SQLException
import java.time.Instant
import java.util.Base64
import java.util.HexFormat
import java.util.UUID

class AuthService(
    private val users: UserRepository,
    private val sessions: AuthSessionRepository,
    private val passwordResets: PasswordResetRepository,
    private val passwordHasher: PasswordHasher,
    private val jwtTokens: JwtTokens,
    private val passwordResetMailer: PasswordResetSender?,
) {
    fun register(request: RegisterRequest): AuthResponse {
        val email = normalizedEmail(request.email)
        val displayName = validatedText(request.displayName, "displayName", 80)
        validateNewPassword(request.password)
        val passwordHash = passwordHasher.hash(request.password)
        val profile = try {
            users.create(email, displayName, passwordHash)
        } catch (failure: SQLException) {
            if (failure.sqlState == "23505") {
                conflict("An account with these details already exists.")
            }
            throw failure
        }
        return profile.toAuthResponse()
    }

    fun login(request: LoginRequest): AuthResponse {
        val email = normalizedEmail(request.email)
        if (request.password.isEmpty() ||
            request.password.toByteArray(StandardCharsets.UTF_8).size > PasswordHasher.MAX_PASSWORD_BYTES
        ) {
            invalidCredentials()
        }
        val account = users.findForLogin(email)
        if (account == null) {
            passwordHasher.hash(request.password)
            invalidCredentials()
        }
        if (!passwordHasher.verify(request.password, account.passwordHash)) {
            invalidCredentials()
        }
        return account.profile.toAuthResponse()
    }

    fun logout(userId: Long, tokenId: UUID) {
        sessions.revoke(userId, tokenId)
    }

    fun requestPasswordReset(request: ForgotPasswordRequest): MessageResponse {
        val mailer = passwordResetMailer
            ?: throw ApiException(
                HttpStatusCode.ServiceUnavailable,
                "password_reset_unavailable",
                "Password reset email is not configured on this server.",
            )
        val email = normalizedEmail(request.email)
        val userId = passwordResets.findUserIdByEmail(email)
            ?: return passwordResetMessage()
        val token = newResetToken()
        val tokenHash = hashResetToken(token)
        passwordResets.create(userId, tokenHash, Instant.now().plusSeconds(RESET_TOKEN_TTL_SECONDS))
        try {
            mailer.send(email, token)
        } catch (failure: PasswordResetDeliveryException) {
            passwordResets.discard(tokenHash)
            throw failure
        }
        return passwordResetMessage()
    }

    fun resetPassword(request: ResetPasswordRequest): MessageResponse {
        if (!RESET_TOKEN_PATTERN.matches(request.token)) {
            invalidResetToken()
        }
        validateNewPassword(request.newPassword)
        val passwordHash = passwordHasher.hash(request.newPassword)
        val tokenHash = hashResetToken(request.token)
        if (!passwordResets.consumeAndChangePassword(tokenHash, passwordHash)) {
            invalidResetToken()
        }
        return MessageResponse("Your password has been updated. Please sign in with your new password.")
    }

    fun profile(userId: Long): UserProfile =
        users.findById(userId) ?: unauthorized()

    fun updateProfile(userId: Long, displayName: String): UserProfile {
        val normalizedName = validatedText(displayName, "displayName", 80)
        return users.updateDisplayName(userId, normalizedName) ?: unauthorized()
    }

    fun changePassword(userId: Long, request: ChangePasswordRequest): MessageResponse {
        val currentHash = users.findPasswordHashById(userId) ?: unauthorized()
        if (request.currentPassword.isEmpty() ||
            request.currentPassword.toByteArray(StandardCharsets.UTF_8).size > PasswordHasher.MAX_PASSWORD_BYTES ||
            !passwordHasher.verify(request.currentPassword, currentHash)
        ) {
            throw ApiException(
                HttpStatusCode.Unauthorized,
                "invalid_current_password",
                "Current password is incorrect.",
            )
        }
        validateNewPassword(request.newPassword)
        if (request.newPassword == request.currentPassword) {
            throw ApiException(
                HttpStatusCode.BadRequest,
                "password_unchanged",
                "New password must be different from your current password.",
            )
        }
        val newHash = passwordHasher.hash(request.newPassword)
        if (!users.updatePassword(userId, newHash)) unauthorized()
        return MessageResponse("Your password has been updated.")
    }

    fun deleteAccount(userId: Long) {
        if (!users.deleteAccount(userId)) unauthorized()
    }

    fun settings(userId: Long): UserSettingsDto {
        users.findById(userId) ?: unauthorized()
        return users.findSettings(userId)
    }

    fun updateSettings(userId: Long, request: UpdateUserSettingsRequest): UserSettingsDto {
        users.findById(userId) ?: unauthorized()
        val unit = request.measurementUnit?.trim()?.lowercase()
        if (unit != null && unit !in ALLOWED_UNITS) {
            throw ApiException(
                HttpStatusCode.BadRequest,
                "invalid_measurement_unit",
                "measurementUnit must be either 'cm' or 'in'.",
            )
        }
        val theme = request.themeMode?.trim()?.lowercase()
        if (theme != null && theme !in ALLOWED_THEMES) {
            throw ApiException(
                HttpStatusCode.BadRequest,
                "invalid_theme_mode",
                "themeMode must be 'light', 'dark', or 'system'.",
            )
        }
        return users.upsertSettings(
            userId,
            request.copy(
                measurementUnit = unit,
                themeMode = theme,
            ),
        )
    }

    private fun UserProfile.toAuthResponse() =
        jwtTokens.issue(this).let { issued ->
            sessions.create(id, issued.tokenId, issued.expiresAt)
            AuthResponse(
                accessToken = issued.accessToken,
                expiresIn = jwtTokens.expiresInSeconds,
                user = this,
            )
        }

    private fun validateNewPassword(password: String) {
        val sizeInBytes = password.toByteArray(StandardCharsets.UTF_8).size
        if (password.length < 12) {
            throw ApiException(
                HttpStatusCode.BadRequest,
                "invalid_password",
                "password must contain at least 12 characters.",
            )
        }
        if (sizeInBytes > PasswordHasher.MAX_PASSWORD_BYTES) {
            throw ApiException(
                HttpStatusCode.BadRequest,
                "invalid_password",
                "password must be no more than 72 UTF-8 bytes.",
            )
        }
    }

    private fun passwordResetMessage() =
        MessageResponse(
            "If an account exists for this email, password reset instructions will be sent.",
        )

    private fun newResetToken(): String =
        ByteArray(32).also(secureRandom::nextBytes)
            .let { Base64.getUrlEncoder().withoutPadding().encodeToString(it) }

    private fun hashResetToken(token: String): String =
        MessageDigest.getInstance("SHA-256")
            .digest(token.toByteArray(StandardCharsets.US_ASCII))
            .let(HexFormat.of()::formatHex)

    private fun invalidResetToken(): Nothing =
        throw ApiException(
            HttpStatusCode.BadRequest,
            "invalid_reset_token",
            "This password reset link is invalid or has expired.",
        )

    private fun invalidCredentials(): Nothing =
        throw ApiException(
            HttpStatusCode.Unauthorized,
            "invalid_credentials",
            "Email or password is incorrect.",
        )

    companion object {
        private const val RESET_TOKEN_TTL_SECONDS = 15 * 60L
        private val RESET_TOKEN_PATTERN = Regex("^[A-Za-z0-9_-]{43}$")
        private val ALLOWED_UNITS = setOf("cm", "in")
        private val ALLOWED_THEMES = setOf("light", "dark", "system")
        private val secureRandom = SecureRandom()
    }
}
