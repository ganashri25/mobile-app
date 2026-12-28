package com.familygrid.api

import com.familygrid.model.ApiError
import io.ktor.http.HttpStatusCode

class ApiException(
    val status: HttpStatusCode,
    val code: String,
    override val message: String,
) : RuntimeException(message)

fun invalid(message: String): Nothing =
    throw ApiException(HttpStatusCode.BadRequest, "invalid_request", message)

fun notFound(resource: String): Nothing =
    throw ApiException(HttpStatusCode.NotFound, "not_found", "$resource was not found.")

fun forbidden(): Nothing =
    throw ApiException(HttpStatusCode.Forbidden, "forbidden", "You do not have access to this resource.")

fun conflict(message: String): Nothing =
    throw ApiException(HttpStatusCode.Conflict, "conflict", message)

fun unauthorized(): Nothing =
    throw ApiException(HttpStatusCode.Unauthorized, "unauthorized", "Authentication is required.")
