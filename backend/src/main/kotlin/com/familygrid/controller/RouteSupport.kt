package com.familygrid.controller

import com.familygrid.api.ApiException
import com.familygrid.api.unauthorized
import com.familygrid.security.AuthenticatedUserPrincipal
import io.ktor.http.HttpStatusCode
import io.ktor.server.application.ApplicationCall
import io.ktor.server.auth.principal

fun ApplicationCall.authenticatedUserId(): Long {
    return principal<AuthenticatedUserPrincipal>()?.userId ?: unauthorized()
}

fun ApplicationCall.pathId(name: String): Long {
    val value = parameters[name]?.toLongOrNull()
    if (value == null || value <= 0) {
        throw ApiException(
            HttpStatusCode.BadRequest,
            "invalid_path_parameter",
            "$name must be a positive integer.",
        )
    }
    return value
}

fun ApplicationCall.optionalQueryId(name: String): Long? {
    val raw = request.queryParameters[name] ?: return null
    val value = raw.toLongOrNull()
    if (value == null || value <= 0) {
        throw ApiException(
            HttpStatusCode.BadRequest,
            "invalid_query_parameter",
            "$name must be a positive integer.",
        )
    }
    return value
}

fun ApplicationCall.optionalQueryText(name: String, maxLength: Int = 200): String? {
    val raw = request.queryParameters[name]?.trim() ?: return null
    if (raw.isEmpty()) return null
    if (raw.length > maxLength) {
        throw ApiException(
            HttpStatusCode.BadRequest,
            "invalid_query_parameter",
            "$name must be at most $maxLength characters.",
        )
    }
    return raw
}
