package com.familygrid

import com.familygrid.model.ApiError
import com.familygrid.model.AuthResponse
import com.familygrid.security.JwtTokens
import com.familygrid.security.PasswordResetSender
import com.zaxxer.hikari.HikariConfig
import com.zaxxer.hikari.HikariDataSource
import io.ktor.client.HttpClient
import io.ktor.client.request.header
import io.ktor.client.request.request
import io.ktor.client.request.setBody
import io.ktor.client.statement.HttpResponse
import io.ktor.client.statement.bodyAsText
import io.ktor.http.ContentType
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpMethod
import io.ktor.http.HttpStatusCode
import io.ktor.http.contentType
import io.ktor.server.testing.ApplicationTestBuilder
import io.ktor.server.testing.testApplication
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import org.junit.jupiter.api.Test
import org.testcontainers.junit.jupiter.Container
import org.testcontainers.junit.jupiter.Testcontainers
import org.testcontainers.containers.PostgreSQLContainer
import org.testcontainers.utility.MountableFile
import java.nio.file.Paths
import java.util.UUID
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

@Testcontainers(disabledWithoutDocker = true)
class FamilygridApiIntegrationTest {
    class FamilygridPostgresContainer(image: String) :
        PostgreSQLContainer<FamilygridPostgresContainer>(image)

    @Test
    fun `authenticated account can use family catalog and data APIs`() = testApplication {
        val dataSource = createAppDataSource()
        try {
            application { module(dataSource, jwtTokens) }

            val email = "api-${UUID.randomUUID()}@example.com"
            val registration = client.api(
                HttpMethod.Post,
                "/api/auth/register",
                body = """{"email":"$email","displayName":"API Tester","password":"Secure-password-123"}""",
            )
            assertEquals(HttpStatusCode.Created, registration.status)
            val token = Json.decodeFromString<AuthResponse>(registration.bodyAsText()).accessToken

            assertEquals(
                HttpStatusCode.OK,
                client.api(HttpMethod.Get, "/api/users/me", token).status,
            )
            assertEquals(
                HttpStatusCode.OK,
                client.api(
                    HttpMethod.Patch,
                    "/api/users/me",
                    token,
                    """{"displayName":"Updated Tester"}""",
                ).status,
            )

            val familyResponse = client.api(
                HttpMethod.Post,
                "/api/families",
                token,
                """{"name":"Family-${UUID.randomUUID()}"}""",
            )
            assertEquals(HttpStatusCode.Created, familyResponse.status)
            val familyId = Json.parseToJsonElement(familyResponse.bodyAsText())
                .jsonObject.getValue("id").toString().toLong()
            val familyPath = "/api/families/$familyId"
            assertEquals(
                HttpStatusCode.BadRequest,
                client.api(
                    HttpMethod.Post,
                    "$familyPath/members",
                    token,
                    """{"name":" ","relationship":"Child"}""",
                ).status,
            )
            assertEquals(
                HttpStatusCode.BadRequest,
                client.api(
                    HttpMethod.Post,
                    "$familyPath/members",
                    token,
                    """{"name":"Child","relationship":""}""",
                ).status,
            )
            assertEquals(HttpStatusCode.OK, client.api(HttpMethod.Get, familyPath, token).status)
            assertEquals(
                HttpStatusCode.OK,
                client.api(HttpMethod.Patch, familyPath, token, """{"name":"Updated Family"}""").status,
            )

            val memberResponse = client.api(
                HttpMethod.Post,
                "$familyPath/members",
                token,
                """{"name":"Child","relationship":"Child"}""",
            )
            assertEquals(HttpStatusCode.Created, memberResponse.status)
            val memberId = Json.parseToJsonElement(memberResponse.bodyAsText())
                .jsonObject.getValue("id").toString().toLong()
            val memberPath = "$familyPath/members/$memberId"
            assertEquals(
                HttpStatusCode.OK,
                client.api(HttpMethod.Get, "$familyPath/members", token).status,
            )
            assertEquals(
                HttpStatusCode.OK,
                client.api(HttpMethod.Get, memberPath, token).status,
            )
            val updatedMember = client.api(
                HttpMethod.Patch,
                memberPath,
                token,
                """{"relationship":"Son"}""",
            )
            assertEquals(HttpStatusCode.OK, updatedMember.status)
            assertEquals(
                "Son",
                Json.parseToJsonElement(updatedMember.bodyAsText())
                    .jsonObject.getValue("relationship").jsonPrimitive.content,
            )
            assertEquals(
                "Son",
                Json.parseToJsonElement(
                    client.api(HttpMethod.Get, memberPath, token).bodyAsText(),
                ).jsonObject.getValue("relationship").jsonPrimitive.content,
            )

            val measurementsPath = "$memberPath/measurements"
            val measurementResponse = client.api(
                HttpMethod.Post,
                measurementsPath,
                token,
                """{"measurementType":"height","value":98.125,"unit":"cm"}""",
            )
            assertEquals(HttpStatusCode.Created, measurementResponse.status)
            val measurementId = Json.parseToJsonElement(measurementResponse.bodyAsText())
                .jsonObject.getValue("id").toString().toLong()
            val measurementPath = "$measurementsPath/$measurementId"
            assertEquals(
                HttpStatusCode.OK,
                client.api(HttpMethod.Get, measurementsPath, token).status,
            )
            val updatedMeasurement = client.api(
                HttpMethod.Patch,
                measurementPath,
                token,
                """{"measurementType":"height","value":99.25,"unit":"in"}""",
            )
            assertEquals(HttpStatusCode.OK, updatedMeasurement.status)
            val updatedMeasurementBody =
                Json.parseToJsonElement(updatedMeasurement.bodyAsText()).jsonObject
            assertEquals("in", updatedMeasurementBody.getValue("unit").jsonPrimitive.content)
            assertEquals(
                99.25,
                updatedMeasurementBody.getValue("value").jsonPrimitive.content.toDouble(),
            )

            val brandName = "Brand-${UUID.randomUUID()}"
            val brandResponse = client.api(
                HttpMethod.Post,
                "/api/brands",
                token,
                """{"name":"$brandName","websiteUrl":"https://example.com"}""",
            )
            assertEquals(HttpStatusCode.Created, brandResponse.status)
            val brandId = Json.parseToJsonElement(brandResponse.bodyAsText())
                .jsonObject.getValue("id").toString().toLong()
            val brandPath = "/api/brands/$brandId"
            assertEquals(HttpStatusCode.OK, client.api(HttpMethod.Get, "/api/brands", token).status)
            assertEquals(HttpStatusCode.OK, client.api(HttpMethod.Get, brandPath, token).status)
            val duplicateBrand = client.api(
                HttpMethod.Post,
                "/api/brands",
                token,
                """{"name":"$brandName"}""",
            )
            assertEquals(HttpStatusCode.Conflict, duplicateBrand.status)
            assertEquals(
                "brand_name_exists",
                Json.decodeFromString<ApiError>(duplicateBrand.bodyAsText()).code,
            )
            val updatedBrandName = "Updated-$brandName"
            assertEquals(
                HttpStatusCode.OK,
                client.api(
                    HttpMethod.Patch,
                    brandPath,
                    token,
                    """{"name":"$updatedBrandName"}""",
                ).status,
            )

            val memberSizesPath = "$memberPath/sizes"
            val memberSizeResponse = client.api(
                HttpMethod.Post,
                memberSizesPath,
                token,
                """{"brandId":$brandId,"category":"clothing","sizeSystem":"standard","label":"4T"}""",
            )
            assertEquals(HttpStatusCode.Created, memberSizeResponse.status)
            val memberSizeId = Json.parseToJsonElement(memberSizeResponse.bodyAsText())
                .jsonObject.getValue("id").jsonPrimitive.content.toLong()
            val memberSizePath = "$memberSizesPath/$memberSizeId"
            assertEquals(HttpStatusCode.OK, client.api(HttpMethod.Get, memberSizesPath, token).status)
            assertEquals(HttpStatusCode.OK, client.api(HttpMethod.Get, memberSizePath, token).status)
            val updatedMemberSize = client.api(
                HttpMethod.Patch,
                memberSizePath,
                token,
                """{"label":"5T"}""",
            )
            assertEquals(HttpStatusCode.OK, updatedMemberSize.status)
            assertEquals(
                "5T",
                Json.parseToJsonElement(updatedMemberSize.bodyAsText())
                    .jsonObject.getValue("label").jsonPrimitive.content,
            )

            val sizeResponse = client.api(
                HttpMethod.Post,
                "$brandPath/sizes",
                token,
                """{"category":"clothing","sizeSystem":"standard","label":"4T"}""",
            )
            assertEquals(HttpStatusCode.Created, sizeResponse.status)
            val sizeId = Json.parseToJsonElement(sizeResponse.bodyAsText())
                .jsonObject.getValue("id").toString().toLong()
            val sizePath = "/api/sizes/$sizeId"
            assertEquals(HttpStatusCode.OK, client.api(HttpMethod.Get, "$brandPath/sizes", token).status)
            assertEquals(HttpStatusCode.OK, client.api(HttpMethod.Get, sizePath, token).status)
            assertEquals(
                HttpStatusCode.OK,
                client.api(HttpMethod.Patch, sizePath, token, """{"sortOrder":2}""").status,
            )

            val purchaseResponse = client.api(
                HttpMethod.Post,
                "$familyPath/purchases",
                token,
                """{"familyMemberId":$memberId,"sizeId":$sizeId,"productName":"Jacket","price":24.5}""",
            )
            assertEquals(HttpStatusCode.Created, purchaseResponse.status)
            val purchaseId = Json.parseToJsonElement(purchaseResponse.bodyAsText())
                .jsonObject.getValue("id").toString().toLong()
            val purchasePath = "$familyPath/purchases/$purchaseId"
            assertEquals(
                HttpStatusCode.OK,
                client.api(HttpMethod.Get, "$familyPath/purchases", token).status,
            )
            assertEquals(
                HttpStatusCode.OK,
                client.api(HttpMethod.Patch, purchasePath, token, """{"price":19.99}""").status,
            )

            val blockedBrandDelete = client.api(HttpMethod.Delete, brandPath, token)
            assertEquals(HttpStatusCode.Conflict, blockedBrandDelete.status)
            assertEquals(
                "brand_has_purchases",
                Json.decodeFromString<ApiError>(blockedBrandDelete.bodyAsText()).code,
            )
            assertEquals(HttpStatusCode.OK, client.api(HttpMethod.Get, brandPath, token).status)
            assertEquals(HttpStatusCode.OK, client.api(HttpMethod.Get, sizePath, token).status)
            assertEquals(HttpStatusCode.OK, client.api(HttpMethod.Get, memberSizePath, token).status)
            assertEquals(HttpStatusCode.OK, client.api(HttpMethod.Get, purchasePath, token).status)

            val directlyDeletedSizeResponse = client.api(
                HttpMethod.Post,
                "$brandPath/sizes",
                token,
                """{"category":"accessories","sizeSystem":"US","label":"M"}""",
            )
            assertEquals(HttpStatusCode.Created, directlyDeletedSizeResponse.status)
            val directlyDeletedSizeId = Json.parseToJsonElement(directlyDeletedSizeResponse.bodyAsText())
                .jsonObject.getValue("id").jsonPrimitive.content.toLong()
            val directlyDeletedSizePath = "/api/sizes/$directlyDeletedSizeId"

            val noteResponse = client.api(
                HttpMethod.Post,
                "$familyPath/notes",
                token,
                """{"body":"Try this size again","purchaseId":$purchaseId}""",
            )
            assertEquals(HttpStatusCode.Created, noteResponse.status)
            val noteId = Json.parseToJsonElement(noteResponse.bodyAsText())
                .jsonObject.getValue("id").toString().toLong()
            val notePath = "$familyPath/notes/$noteId"
            assertEquals(HttpStatusCode.OK, client.api(HttpMethod.Get, "$familyPath/notes", token).status)
            assertEquals(HttpStatusCode.OK, client.api(HttpMethod.Get, notePath, token).status)
            assertEquals(
                HttpStatusCode.OK,
                client.api(HttpMethod.Patch, notePath, token, """{"body":"Keep this size"}""").status,
            )

            assertEquals(HttpStatusCode.NoContent, client.api(HttpMethod.Delete, notePath, token).status)
            val purchaseNoteResponse = client.api(
                HttpMethod.Post,
                "$familyPath/notes",
                token,
                """{"body":"Delete with purchase","purchaseId":$purchaseId}""",
            )
            assertEquals(HttpStatusCode.Created, purchaseNoteResponse.status)
            val purchaseNoteId = Json.parseToJsonElement(purchaseNoteResponse.bodyAsText())
                .jsonObject.getValue("id").jsonPrimitive.content.toLong()
            assertEquals(HttpStatusCode.NoContent, client.api(HttpMethod.Delete, purchasePath, token).status)
            assertEquals(
                HttpStatusCode.NotFound,
                client.api(HttpMethod.Get, "$familyPath/notes/$purchaseNoteId", token).status,
            )
            assertEquals(
                HttpStatusCode.NoContent,
                client.api(HttpMethod.Delete, measurementPath, token).status,
            )
            assertEquals(
                HttpStatusCode.NotFound,
                client.api(HttpMethod.Get, measurementPath, token).status,
            )
            assertEquals(
                HttpStatusCode.NoContent,
                client.api(HttpMethod.Delete, memberSizePath, token).status,
            )
            assertEquals(
                HttpStatusCode.NotFound,
                client.api(HttpMethod.Get, memberSizePath, token).status,
            )

            val cascadeMemberSizeResponse = client.api(
                HttpMethod.Post,
                memberSizesPath,
                token,
                """{"brandId":$brandId,"category":"shoes","sizeSystem":"EU","label":"30"}""",
            )
            assertEquals(HttpStatusCode.Created, cascadeMemberSizeResponse.status)
            val cascadeMemberSizeId =
                Json.parseToJsonElement(cascadeMemberSizeResponse.bodyAsText())
                    .jsonObject.getValue("id").jsonPrimitive.content.toLong()
            val cascadeMemberSizePath = "$memberSizesPath/$cascadeMemberSizeId"
            assertEquals(
                HttpStatusCode.NoContent,
                client.api(HttpMethod.Delete, directlyDeletedSizePath, token).status,
            )
            assertEquals(
                HttpStatusCode.NotFound,
                client.api(HttpMethod.Get, directlyDeletedSizePath, token).status,
            )
            assertEquals(HttpStatusCode.NoContent, client.api(HttpMethod.Delete, brandPath, token).status)
            assertEquals(HttpStatusCode.NotFound, client.api(HttpMethod.Get, brandPath, token).status)
            assertEquals(HttpStatusCode.NotFound, client.api(HttpMethod.Get, sizePath, token).status)
            assertEquals(
                HttpStatusCode.NotFound,
                client.api(HttpMethod.Get, cascadeMemberSizePath, token).status,
            )
            assertEquals(
                HttpStatusCode.NotFound,
                client.api(HttpMethod.Get, "$brandPath/sizes", token).status,
            )
            val remainingMemberSizes = client.api(HttpMethod.Get, memberSizesPath, token)
            assertEquals(HttpStatusCode.OK, remainingMemberSizes.status)
            assertEquals(
                0,
                Json.parseToJsonElement(remainingMemberSizes.bodyAsText()).jsonArray.size,
            )
            assertEquals(HttpStatusCode.NoContent, client.api(HttpMethod.Delete, memberPath, token).status)
            val remainingMembers = client.api(HttpMethod.Get, "$familyPath/members", token)
            assertEquals(HttpStatusCode.OK, remainingMembers.status)
            val remainingMemberIds = Json.parseToJsonElement(remainingMembers.bodyAsText())
                .jsonArray
                .map { it.jsonObject.getValue("id").jsonPrimitive.content.toLong() }
            assertFalse(memberId in remainingMemberIds)
            assertEquals(
                HttpStatusCode.NotFound,
                client.api(HttpMethod.Get, memberPath, token).status,
            )
            assertEquals(HttpStatusCode.NoContent, client.api(HttpMethod.Delete, familyPath, token).status)
            assertEquals(HttpStatusCode.NoContent, client.api(HttpMethod.Post, "/api/auth/logout", token).status)
            assertEquals(HttpStatusCode.Unauthorized, client.api(HttpMethod.Get, "/api/users/me", token).status)
        } finally {
            dataSource.close()
        }
    }

    @Test
    fun `account cannot read another families data`() = testApplication {
        val dataSource = createAppDataSource()
        try {
            application { module(dataSource, jwtTokens) }
            val ownerToken = register("owner-${UUID.randomUUID()}@example.com")
            val familyResponse = client.api(
                HttpMethod.Post,
                "/api/families",
                ownerToken,
                """{"name":"Private-${UUID.randomUUID()}"}""",
            )
            val familyId = Json.parseToJsonElement(familyResponse.bodyAsText())
                .jsonObject.getValue("id").toString().toLong()
            val otherToken = register("other-${UUID.randomUUID()}@example.com")

            assertEquals(
                HttpStatusCode.NotFound,
                client.api(HttpMethod.Get, "/api/families/$familyId", otherToken).status,
            )
            assertEquals(
                HttpStatusCode.NotFound,
                client.api(HttpMethod.Get, "/api/families/$familyId/notes", otherToken).status,
            )
        } finally {
            dataSource.close()
        }
    }

    @Test
    fun `password reset is one time and revokes existing sessions`() = testApplication {
        val dataSource = createAppDataSource()
        val mailer = CapturingResetSender()
        try {
            application { module(dataSource, jwtTokens, mailer) }
            val email = "reset-${UUID.randomUUID()}@example.com"
            val oldToken = register(email)

            val requestResponse = client.api(
                HttpMethod.Post,
                "/api/auth/forgot-password",
                body = """{"email":"$email"}""",
            )
            assertEquals(HttpStatusCode.Accepted, requestResponse.status)
            val resetToken = checkNotNull(mailer.token)

            val resetResponse = client.api(
                HttpMethod.Post,
                "/api/auth/reset-password",
                body = """{"token":"$resetToken","newPassword":"New-secure-password-456"}""",
            )
            assertEquals(HttpStatusCode.OK, resetResponse.status)
            assertEquals(
                HttpStatusCode.Unauthorized,
                client.api(HttpMethod.Get, "/api/users/me", oldToken).status,
            )
            assertEquals(
                HttpStatusCode.BadRequest,
                client.api(
                    HttpMethod.Post,
                    "/api/auth/reset-password",
                    body = """{"token":"$resetToken","newPassword":"Another-secure-password-789"}""",
                ).status,
            )

            val loginResponse = client.api(
                HttpMethod.Post,
                "/api/auth/login",
                body = """{"email":"$email","password":"New-secure-password-456"}""",
            )
            assertEquals(HttpStatusCode.OK, loginResponse.status)
            val freshToken = Json.decodeFromString<AuthResponse>(loginResponse.bodyAsText()).accessToken
            val invalidLogin = client.api(
                HttpMethod.Post,
                "/api/auth/login",
                body = """{"email":"$email","password":"Secure-password-123"}""",
            )
            assertEquals(HttpStatusCode.Unauthorized, invalidLogin.status)
            val loginError = Json.decodeFromString<ApiError>(invalidLogin.bodyAsText())
            assertEquals("invalid_credentials", loginError.code)
            assertEquals("Email or password is incorrect.", loginError.message)
            assertEquals(
                HttpStatusCode.NoContent,
                client.api(HttpMethod.Post, "/api/auth/logout", freshToken).status,
            )
            assertEquals(
                HttpStatusCode.Unauthorized,
                client.api(HttpMethod.Get, "/api/users/me", freshToken).status,
            )
        } finally {
            dataSource.close()
        }
    }

    @Test
    fun `delete account removes sole owned family and invalidates token`() = testApplication {
        val dataSource = createAppDataSource()
        application { module(dataSource = dataSource, jwtTokens = jwtTokens) }
        try {
            val email = "delete-${UUID.randomUUID()}@example.com"
            val token = register(email)

            val familyResponse = client.api(
                HttpMethod.Post,
                "/api/families",
                token,
                """{"name":"Temporary Family ${UUID.randomUUID()}"}""",
            )
            assertEquals(HttpStatusCode.Created, familyResponse.status)

            assertEquals(
                HttpStatusCode.NoContent,
                client.api(HttpMethod.Delete, "/api/users/me", token).status,
            )
            assertEquals(
                HttpStatusCode.Unauthorized,
                client.api(HttpMethod.Get, "/api/users/me", token).status,
            )
            assertEquals(
                HttpStatusCode.Unauthorized,
                client.api(
                    HttpMethod.Post,
                    "/api/auth/login",
                    body = """{"email":"$email","password":"Secure-password-123"}""",
                ).status,
            )
        } finally {
            dataSource.close()
        }
    }

    @Test
    fun `user settings default update partially and reject invalid values`() = testApplication {
        val dataSource = createAppDataSource()
        application { module(dataSource = dataSource, jwtTokens = jwtTokens) }
        try {
            val token = register("settings-${UUID.randomUUID()}@example.com")

            val initialResponse = client.api(HttpMethod.Get, "/api/users/me/settings", token)
            assertEquals(HttpStatusCode.OK, initialResponse.status)
            assertTrue(initialResponse.bodyAsText().contains(""""measurementUnit":"cm""""))
            assertTrue(initialResponse.bodyAsText().contains(""""themeMode":"system""""))

            val updatedResponse = client.api(
                HttpMethod.Patch,
                "/api/users/me/settings",
                token,
                """{"notificationsEnabled":false,"measurementUnit":"in","themeMode":"dark"}""",
            )
            assertEquals(HttpStatusCode.OK, updatedResponse.status)
            val updatedBody = updatedResponse.bodyAsText()
            assertTrue(updatedBody.contains(""""notificationsEnabled":false"""))
            assertTrue(updatedBody.contains(""""emailNotifications":true"""))
            assertTrue(updatedBody.contains(""""measurementUnit":"in""""))
            assertTrue(updatedBody.contains(""""themeMode":"dark""""))

            val reloadResponse = client.api(HttpMethod.Get, "/api/users/me/settings", token)
            assertEquals(HttpStatusCode.OK, reloadResponse.status)
            val reloadedBody = reloadResponse.bodyAsText()
            assertTrue(reloadedBody.contains(""""measurementUnit":"in""""))
            assertTrue(reloadedBody.contains(""""themeMode":"dark""""))

            assertEquals(
                HttpStatusCode.BadRequest,
                client.api(
                    HttpMethod.Patch,
                    "/api/users/me/settings",
                    token,
                    """{"measurementUnit":"yards"}""",
                ).status,
            )
            assertEquals(
                HttpStatusCode.BadRequest,
                client.api(
                    HttpMethod.Patch,
                    "/api/users/me/settings",
                    token,
                    """{"themeMode":"neon"}""",
                ).status,
            )
        } finally {
            dataSource.close()
        }
    }

    private suspend fun ApplicationTestBuilder.register(email: String): String {
        val response = client.api(
            HttpMethod.Post,
            "/api/auth/register",
            body = """{"email":"$email","displayName":"Tester","password":"Secure-password-123"}""",
        )
        assertEquals(HttpStatusCode.Created, response.status)
        return Json.decodeFromString<AuthResponse>(response.bodyAsText()).accessToken
    }

    private class CapturingResetSender : PasswordResetSender {
        var token: String? = null

        override fun send(email: String, token: String) {
            this.token = token
        }
    }

    private fun createAppDataSource() =
        HikariDataSource(
            HikariConfig().apply {
                jdbcUrl = postgres.jdbcUrl
                username = APP_USERNAME
                password = APP_PASSWORD
                driverClassName = "org.postgresql.Driver"
                addDataSourceProperty("sslmode", "disable")
                connectionInitSql = "SET TIME ZONE 'UTC'"
                maximumPoolSize = 3
            },
        )

    private suspend fun HttpClient.api(
        method: HttpMethod,
        path: String,
        token: String? = null,
        body: String? = null,
    ): HttpResponse =
        request(path) {
            this.method = method
            token?.let { header(HttpHeaders.Authorization, "Bearer $it") }
            if (body != null) {
                contentType(ContentType.Application.Json)
                setBody(body)
            }
        }

    companion object {
        private const val APP_USERNAME = "familygrid_app"
        private const val APP_PASSWORD = "integration-test-app-password"
        private val jwtTokens = JwtTokens.fromEnvironment(
            mapOf("JWT_SECRET" to "integration-test-jwt-secret-with-32-bytes"),
        )

        @Container
        @JvmField
        val postgres: FamilygridPostgresContainer = FamilygridPostgresContainer("postgres:16-alpine")
            .withDatabaseName("familygrid")
            .withUsername("familygrid_admin")
            .withPassword("integration-test-admin-password")
            .withEnv("FAMILYGRID_APP_PASSWORD", APP_PASSWORD)
            .withCopyFileToContainer(migration("001_schema.sql"), "/docker-entrypoint-initdb.d/001_schema.sql")
            .withCopyFileToContainer(
                migration("002_family_data.sql"),
                "/docker-entrypoint-initdb.d/002_family_data.sql",
            )
            .withCopyFileToContainer(migration("003_app_role.sql"), "/docker-entrypoint-initdb.d/003_app_role.sql")
            .withCopyFileToContainer(migration("004_api_access.sql"), "/docker-entrypoint-initdb.d/004_api_access.sql")
            .withCopyFileToContainer(migration("005_auth_security.sql"), "/docker-entrypoint-initdb.d/005_auth_security.sql")
            .withCopyFileToContainer(
                migration("006_family_member_sizes.sql"),
                "/docker-entrypoint-initdb.d/006_family_member_sizes.sql",
            )
            .withCopyFileToContainer(
                migration("007_delete_account_permission.sql"),
                "/docker-entrypoint-initdb.d/007_delete_account_permission.sql",
            )
            .withCopyFileToContainer(
                migration("008_user_settings.sql"),
                "/docker-entrypoint-initdb.d/008_user_settings.sql",
            )

        private fun migration(filename: String): MountableFile =
            MountableFile.forHostPath(
                Paths.get("..", "database", "init", filename).toAbsolutePath().normalize(),
            )
    }
}
