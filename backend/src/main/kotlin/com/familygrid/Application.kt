package com.familygrid

import com.familygrid.api.ApiException
import com.familygrid.controller.authRoutes
import com.familygrid.controller.catalogRoutes
import com.familygrid.controller.familyRoutes
import com.familygrid.model.ApiError
import com.familygrid.persistence.CatalogRepository
import com.familygrid.persistence.AuthSessionRepository
import com.familygrid.persistence.FamilyDataRepository
import com.familygrid.persistence.FamilyRepository
import com.familygrid.persistence.PasswordResetRepository
import com.familygrid.persistence.UserRepository
import com.familygrid.security.AuthenticatedUserPrincipal
import com.familygrid.security.JwtTokens
import com.familygrid.security.PasswordHasher
import com.familygrid.security.PasswordResetDeliveryException
import com.familygrid.security.PasswordResetMailer
import com.familygrid.security.PasswordResetSender
import com.familygrid.service.AuthService
import com.familygrid.service.CatalogService
import com.familygrid.service.FamilyDataService
import com.familygrid.service.FamilyService
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpMethod
import io.ktor.http.HttpStatusCode
import io.ktor.serialization.kotlinx.json.json
import io.ktor.server.application.Application
import io.ktor.server.application.ApplicationStopped
import io.ktor.server.application.install
import io.ktor.server.application.log
import io.ktor.server.auth.Authentication
import io.ktor.server.auth.jwt.jwt
import io.ktor.server.engine.embeddedServer
import io.ktor.server.netty.Netty
import io.ktor.server.plugins.BadRequestException
import io.ktor.server.plugins.ContentTransformationException
import io.ktor.server.plugins.contentnegotiation.ContentNegotiation
import io.ktor.server.plugins.cors.routing.CORS
import io.ktor.server.plugins.statuspages.StatusPages
import io.ktor.server.response.respond
import io.ktor.server.routing.get
import io.ktor.server.routing.routing
import kotlinx.serialization.SerializationException
import kotlinx.serialization.json.Json
import java.net.URI
import java.sql.SQLException
import java.util.UUID
import javax.sql.DataSource

fun main() {
    val port = (System.getenv("PORT") ?: "8080").toInt()
    embeddedServer(Netty, host = "0.0.0.0", port = port) {
        module()
    }.start(wait = true)
}

fun Application.module() {
    val jwtTokens = JwtTokens.fromEnvironment()
    val dataSource = DatabaseFactory.create()
    dataSource.connection.use { connection ->
        check(connection.isValid(2)) { "PostgreSQL connection check failed." }
    }
    monitor.subscribe(ApplicationStopped) { dataSource.close() }
    module(dataSource, jwtTokens)
}

fun Application.module(
    dataSource: DataSource,
    jwtTokens: JwtTokens,
    passwordResetSender: PasswordResetSender? = PasswordResetMailer.fromEnvironment(),
    corsAllowedOrigins: List<String> = configuredCorsOrigins(),
) {
    val users = UserRepository(dataSource)
    val sessions = AuthSessionRepository(dataSource)
    val passwordResets = PasswordResetRepository(dataSource)
    val familyRepository = FamilyRepository(dataSource)
    val catalogRepository = CatalogRepository(dataSource)
    val familyDataRepository = FamilyDataRepository(dataSource)

    install(ContentNegotiation) {
        json(Json {
            ignoreUnknownKeys = false
            isLenient = false
        })
    }
    install(CORS) {
        corsAllowedOrigins.forEach { origin ->
            val uri = URI(origin)
            require(
                uri.scheme in setOf("http", "https") &&
                    !uri.host.isNullOrBlank() &&
                    uri.userInfo == null &&
                    uri.rawPath.isNullOrEmpty() &&
                    uri.query == null &&
                    uri.fragment == null,
            ) {
                "CORS_ALLOWED_ORIGINS entries must be HTTP(S) origins without paths."
            }
            val host = uri.host + if (uri.port == -1) "" else ":${uri.port}"
            allowHost(host, schemes = listOf(uri.scheme))
        }
        allowMethod(HttpMethod.Get)
        allowMethod(HttpMethod.Post)
        allowMethod(HttpMethod.Patch)
        allowMethod(HttpMethod.Delete)
        allowHeader(HttpHeaders.Authorization)
        allowHeader(HttpHeaders.ContentType)
    }
    install(Authentication) {
        jwt("familygrid-auth") {
            verifier(jwtTokens.verifier)
            validate { credential ->
                val userId = credential.payload.subject?.toLongOrNull()
                val tokenId = try {
                    credential.payload.id?.let(UUID::fromString)
                } catch (_: IllegalArgumentException) {
                    null
                }
                if (userId != null && userId > 0 && tokenId != null &&
                    sessions.isActive(userId, tokenId)
                ) AuthenticatedUserPrincipal(userId, tokenId) else null
            }
            challenge { _, _ ->
                call.respond(
                    HttpStatusCode.Unauthorized,
                    ApiError("unauthorized", "A valid bearer token is required."),
                )
            }
        }
    }
    install(StatusPages) {
        exception<ApiException> { call, failure ->
            call.respond(
                failure.status,
                ApiError(failure.code, failure.message),
            )
        }
        exception<ContentTransformationException> { call, _ ->
            call.respond(
                HttpStatusCode.BadRequest,
                ApiError("invalid_json", "The request body is missing or is not valid for this endpoint."),
            )
        }
        exception<SerializationException> { call, _ ->
            call.respond(
                HttpStatusCode.BadRequest,
                ApiError("invalid_json", "The request body contains invalid JSON."),
            )
        }
        exception<BadRequestException> { call, _ ->
            call.respond(
                HttpStatusCode.BadRequest,
                ApiError("invalid_request", "The request could not be processed."),
            )
        }
        exception<SQLException> { call, failure ->
            val sqlState = failure.sqlState
            when (sqlState) {
                "23505" -> call.respond(
                    HttpStatusCode.Conflict,
                    ApiError("conflict", "A record with the same unique value already exists."),
                )
                "23503" -> call.respond(
                    HttpStatusCode.Conflict,
                    ApiError("related_record_conflict", "The change conflicts with related records."),
                )
                "23502", "23514", "22003", "22007", "22008", "22P02" -> call.respond(
                    HttpStatusCode.BadRequest,
                    ApiError("invalid_data", "One or more values violate database constraints."),
                )
                else -> {
                    call.application.log.error(
                        "Database request failed (SQLSTATE: ${sqlState ?: "unknown"}).",
                        failure,
                    )
                    call.respond(
                        HttpStatusCode.InternalServerError,
                        ApiError("internal_error", "The request could not be completed."),
                    )
                }
            }
        }
        exception<PasswordResetDeliveryException> { call, _ ->
            call.application.log.error("Password reset email delivery failed.")
            call.respond(
                HttpStatusCode.ServiceUnavailable,
                ApiError(
                    "password_reset_delivery_failed",
                    "We couldn't send the password reset email. Please try again later.",
                ),
            )
        }
        status(HttpStatusCode.NotFound) { call, _ ->
            call.respond(
                HttpStatusCode.NotFound,
                ApiError("not_found", "The requested endpoint was not found."),
            )
        }
    }

    val authService = AuthService(
        users = users,
        sessions = sessions,
        passwordResets = passwordResets,
        passwordHasher = PasswordHasher(),
        jwtTokens = jwtTokens,
        passwordResetMailer = passwordResetSender,
    )
    val familyService = FamilyService(familyRepository, users)
    val catalogService = CatalogService(catalogRepository)
    val familyDataService =
        FamilyDataService(familyRepository, catalogRepository, familyDataRepository)

    routing {
        get("/health") {
            call.respond(HealthResponse(status = "ok"))
        }
        authRoutes(authService)
        familyRoutes(familyService, familyDataService)
        catalogRoutes(catalogService)
    }
}

private fun configuredCorsOrigins(): List<String> {
    val configured = System.getenv("CORS_ALLOWED_ORIGINS") ?: return listOf(
        "http://localhost:5173",
        "http://127.0.0.1:5173",
    )
    return configured.split(',').map(String::trim).filter(String::isNotEmpty)
}

@kotlinx.serialization.Serializable
data class HealthResponse(val status: String)
