package com.familygrid.security

import com.auth0.jwt.JWT
import com.auth0.jwt.algorithms.Algorithm
import com.auth0.jwt.interfaces.JWTVerifier
import com.familygrid.model.UserProfile
import java.time.Instant
import java.util.Date
import java.util.UUID

data class IssuedJwt(
    val accessToken: String,
    val tokenId: UUID,
    val expiresAt: Instant,
)

class JwtTokens private constructor(
    private val secret: String,
    val issuer: String,
    val audience: String,
) {
    val expiresInSeconds: Long = 3600

    val verifier: JWTVerifier = JWT.require(Algorithm.HMAC256(secret))
        .withIssuer(issuer)
        .withAudience(audience)
        .build()

    fun issue(user: UserProfile): IssuedJwt {
        val now = Instant.now()
        val tokenId = UUID.randomUUID()
        val expiresAt = now.plusSeconds(expiresInSeconds)
        val token = JWT.create()
            .withIssuer(issuer)
            .withAudience(audience)
            .withSubject(user.id.toString())
            .withClaim("email", user.email)
            .withJWTId(tokenId.toString())
            .withIssuedAt(Date.from(now))
            .withExpiresAt(Date.from(expiresAt))
            .sign(Algorithm.HMAC256(secret))
        return IssuedJwt(token, tokenId, expiresAt)
    }

    companion object {
        fun fromEnvironment(environment: Map<String, String> = System.getenv()): JwtTokens {
            val secret = environment["JWT_SECRET"]
                ?: throw IllegalStateException("JWT_SECRET must be configured.")
            require(secret.toByteArray(Charsets.UTF_8).size >= 32) {
                "JWT_SECRET must contain at least 32 UTF-8 bytes."
            }
            val issuer = environment["JWT_ISSUER"]?.takeIf(String::isNotBlank)
                ?: "familygrid-api"
            val audience = environment["JWT_AUDIENCE"]?.takeIf(String::isNotBlank)
                ?: "familygrid-clients"
            return JwtTokens(secret, issuer, audience)
        }
    }
}
