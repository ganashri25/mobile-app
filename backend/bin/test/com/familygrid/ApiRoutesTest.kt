package com.familygrid

import com.familygrid.security.JwtTokens
import io.ktor.client.request.get
import io.ktor.client.request.header
import io.ktor.client.request.options
import io.ktor.client.request.post
import io.ktor.client.request.setBody
import io.ktor.client.statement.bodyAsText
import io.ktor.http.ContentType
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpStatusCode
import io.ktor.http.contentType
import io.ktor.server.testing.testApplication
import java.lang.reflect.Proxy
import javax.sql.DataSource
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class ApiRoutesTest {
    private val dataSource = Proxy.newProxyInstance(
        DataSource::class.java.classLoader,
        arrayOf(DataSource::class.java),
    ) { _, method, _ ->
        throw UnsupportedOperationException("Unexpected database access: ${method.name}")
    } as DataSource

    private val tokens = JwtTokens.fromEnvironment(
        mapOf("JWT_SECRET" to "test-only-signing-secret-that-is-long-enough"),
    )

    @Test
    fun `family endpoints require a bearer token`() = testApplication {
        application { module(dataSource, tokens, null) }

        val response = client.get("/api/families")

        assertEquals(HttpStatusCode.Unauthorized, response.status)
        assertTrue(response.bodyAsText().contains("unauthorized"))
    }

    @Test
    fun `CORS allows configured HTTPS frontend origins and authorization headers`() =
        testApplication {
            application {
                module(
                    dataSource,
                    tokens,
                    null,
                    corsAllowedOrigins = listOf("https://ganashri25.github.io"),
                )
            }

            val response = client.options("/api/auth/login") {
                header(HttpHeaders.Origin, "https://ganashri25.github.io")
                header(HttpHeaders.AccessControlRequestMethod, "POST")
                header(HttpHeaders.AccessControlRequestHeaders, "authorization,content-type")
            }

            assertEquals(HttpStatusCode.OK, response.status)
            assertEquals(
                "https://ganashri25.github.io",
                response.headers[HttpHeaders.AccessControlAllowOrigin],
            )
            assertTrue(
                response.headers[HttpHeaders.AccessControlAllowHeaders]
                    .orEmpty()
                    .contains("authorization", ignoreCase = true),
            )
        }

    @Test
    fun `CORS rejects origins that are not configured`() = testApplication {
        application {
            module(
                dataSource,
                tokens,
                null,
                corsAllowedOrigins = listOf("https://ganashri25.github.io"),
            )
        }

        val response = client.options("/api/auth/login") {
            header(HttpHeaders.Origin, "https://untrusted.example")
            header(HttpHeaders.AccessControlRequestMethod, "POST")
        }

        assertTrue(response.headers[HttpHeaders.AccessControlAllowOrigin] == null)
    }

    @Test
    fun `registration rejects a weak password before database access`() = testApplication {
        application { module(dataSource, tokens, null) }

        val response = client.post("/api/auth/register") {
            contentType(ContentType.Application.Json)
            setBody(
                """{"email":"person@example.com","displayName":"Person","password":"short"}""",
            )
        }

        assertEquals(HttpStatusCode.BadRequest, response.status)
        assertTrue(response.bodyAsText().contains("invalid_password"))
    }

    @Test
    fun `login reports invalid credentials without exposing account details`() = testApplication {
        application { module(dataSource, tokens, null) }

        val response = client.post("/api/auth/login") {
            contentType(ContentType.Application.Json)
            setBody("""{"email":"person@example.com","password":""}""")
        }

        assertEquals(HttpStatusCode.Unauthorized, response.status)
        val errorBody = response.bodyAsText()
        assertTrue(errorBody.contains("invalid_credentials"))
        assertTrue(errorBody.contains("Email or password is incorrect."))
    }

    @Test
    fun `malformed JSON receives a structured client error`() = testApplication {
        application { module(dataSource, tokens, null) }

        val response = client.post("/api/auth/register") {
            contentType(ContentType.Application.Json)
            setBody("""{"email":""")
        }

        assertEquals(HttpStatusCode.BadRequest, response.status)
        val errorBody = response.bodyAsText()
        assertTrue(errorBody.contains("\"code\""))
        assertTrue(errorBody.contains("\"message\""))
    }

    @Test
    fun `forgot password reports missing email configuration instead of success`() =
        testApplication {
            application { module(dataSource, tokens, null) }

            val response = client.post("/api/auth/forgot-password") {
                contentType(ContentType.Application.Json)
                setBody("""{"email":"person@example.com"}""")
            }

            assertEquals(HttpStatusCode.ServiceUnavailable, response.status)
            assertTrue(response.bodyAsText().contains("password_reset_unavailable"))
        }
}
