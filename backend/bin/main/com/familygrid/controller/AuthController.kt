package com.familygrid.controller

import com.familygrid.model.LoginRequest
import com.familygrid.model.ForgotPasswordRequest
import com.familygrid.model.RegisterRequest
import com.familygrid.model.ResetPasswordRequest
import com.familygrid.security.AuthenticatedUserPrincipal
import com.familygrid.service.AuthService
import io.ktor.http.HttpStatusCode
import io.ktor.server.application.call
import io.ktor.server.auth.authenticate
import io.ktor.server.auth.principal
import io.ktor.server.request.receive
import io.ktor.server.response.respond
import io.ktor.server.routing.Route
import io.ktor.server.routing.delete
import io.ktor.server.routing.get
import io.ktor.server.routing.patch
import io.ktor.server.routing.post
import io.ktor.server.routing.route

fun Route.authRoutes(service: AuthService) {
    route("/api/auth") {
        post("/register") {
            call.respond(HttpStatusCode.Created, service.register(call.receive<RegisterRequest>()))
        }
        post("/login") {
            call.respond(service.login(call.receive<LoginRequest>()))
        }
        post("/forgot-password") {
            call.respond(
                HttpStatusCode.Accepted,
                service.requestPasswordReset(call.receive<ForgotPasswordRequest>()),
            )
        }
        post("/reset-password") {
            call.respond(service.resetPassword(call.receive<ResetPasswordRequest>()))
        }
    }

    authenticate("familygrid-auth") {
        post("/api/auth/logout") {
            val principal = call.principal<AuthenticatedUserPrincipal>()
                ?: com.familygrid.api.unauthorized()
            service.logout(principal.userId, principal.tokenId)
            call.respond(HttpStatusCode.NoContent)
        }
        route("/api/users") {
            get("/me") {
                call.respond(service.profile(call.authenticatedUserId()))
            }
            patch("/me") {
                val request = call.receive<com.familygrid.model.UpdateProfileRequest>()
                call.respond(
                    service.updateProfile(call.authenticatedUserId(), request.displayName),
                )
            }
            post("/me/password") {
                val request = call.receive<com.familygrid.model.ChangePasswordRequest>()
                call.respond(
                    service.changePassword(call.authenticatedUserId(), request),
                )
            }
            delete("/me") {
                service.deleteAccount(call.authenticatedUserId())
                call.respond(HttpStatusCode.NoContent)
            }
            get("/me/settings") {
                call.respond(service.settings(call.authenticatedUserId()))
            }
            patch("/me/settings") {
                val request = call.receive<com.familygrid.model.UpdateUserSettingsRequest>()
                call.respond(service.updateSettings(call.authenticatedUserId(), request))
            }
        }
    }
}
