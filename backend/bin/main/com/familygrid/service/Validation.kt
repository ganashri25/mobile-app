package com.familygrid.service

import com.familygrid.api.invalid
import java.net.URI
import java.net.URISyntaxException
import java.time.OffsetDateTime
import java.time.format.DateTimeParseException

internal fun validatedText(value: String, field: String, maxLength: Int): String {
    val normalized = value.trim()
    if (normalized.isEmpty()) invalid("$field must not be empty.")
    if (normalized.length > maxLength) invalid("$field must be at most $maxLength characters.")
    return normalized
}

internal fun normalizedEmail(value: String): String {
    val email = value.trim().lowercase()
    if (email.length > 320 || !EMAIL_PATTERN.matches(email)) {
        invalid("email must be a valid email address.")
    }
    return email
}

internal fun websiteUrl(value: String?): String? {
    if (value == null) return null
    val normalized = value.trim()
    if (normalized.isEmpty()) invalid("websiteUrl must not be empty when provided.")
    val uri = try {
        URI(normalized)
    } catch (_: URISyntaxException) {
        invalid("websiteUrl must be an absolute HTTPS URL.")
    } catch (_: IllegalArgumentException) {
        invalid("websiteUrl must be an absolute HTTPS URL.")
    }
    if (uri.scheme != "https" || uri.host.isNullOrBlank() || uri.userInfo != null) {
        invalid("websiteUrl must be an absolute HTTPS URL without embedded credentials.")
    }
    return normalized
}

internal fun validatedInstant(value: String?, field: String): String {
    if (value == null) return OffsetDateTime.now().toString()
    try {
        return OffsetDateTime.parse(value).toString()
    } catch (_: DateTimeParseException) {
        invalid("$field must be an ISO-8601 timestamp with an offset.")
    }
}

internal fun validatedDate(value: String?, field: String): String {
    if (value == null) return java.time.LocalDate.now(java.time.ZoneOffset.UTC).toString()
    try {
        return java.time.LocalDate.parse(value).toString()
    } catch (_: DateTimeParseException) {
        invalid("$field must be an ISO-8601 date (YYYY-MM-DD).")
    }
}

private val EMAIL_PATTERN = Regex("^[^\\s@]+@[^\\s@]+\\.[^\\s@]+$")
