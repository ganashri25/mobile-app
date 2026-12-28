package com.familygrid.security

import jakarta.mail.Authenticator
import jakarta.mail.Message
import jakarta.mail.MessagingException
import jakarta.mail.PasswordAuthentication
import jakarta.mail.Session
import jakarta.mail.Transport
import jakarta.mail.internet.MimeMessage
import java.net.URI
import java.util.Properties

class PasswordResetDeliveryException(cause: MessagingException) :
    RuntimeException("Password reset email could not be delivered.", cause)

fun interface PasswordResetSender {
    fun send(email: String, token: String)
}

class PasswordResetMailer private constructor(
    private val host: String,
    private val port: Int,
    private val username: String,
    private val password: String,
    private val from: String,
    private val publicUrl: String,
) : PasswordResetSender {
    override fun send(email: String, token: String) {
        val properties = Properties().apply {
            setProperty("mail.smtp.host", host)
            setProperty("mail.smtp.port", port.toString())
            setProperty("mail.smtp.auth", "true")
            setProperty("mail.smtp.starttls.enable", "true")
            setProperty("mail.smtp.starttls.required", "true")
            setProperty("mail.smtp.ssl.checkserveridentity", "true")
            setProperty("mail.smtp.connectiontimeout", "10000")
            setProperty("mail.smtp.timeout", "10000")
            setProperty("mail.smtp.writetimeout", "10000")
        }
        val session = Session.getInstance(
            properties,
            object : Authenticator() {
                override fun getPasswordAuthentication() =
                    PasswordAuthentication(username, password)
            },
        )
        try {
            val resetLink = "${publicUrl.trimEnd('/')}/reset-password#token=$token"
            val message = MimeMessage(session).apply {
                setFrom(this@PasswordResetMailer.from)
                setRecipients(Message.RecipientType.TO, email)
                subject = "Reset your Familygrid password"
                setText(
                    """
                    We received a request to reset the password for your Familygrid account.

                    Open this one-time link within 15 minutes:
                    $resetLink

                    If you did not request this change, you can ignore this email.
                    """.trimIndent(),
                    Charsets.UTF_8.name(),
                )
            }
            Transport.send(message)
        } catch (failure: MessagingException) {
            throw PasswordResetDeliveryException(failure)
        }
    }

    companion object {
        fun fromEnvironment(environment: Map<String, String> = System.getenv()): PasswordResetMailer? {
            val keys = listOf(
                "SMTP_HOST",
                "SMTP_USERNAME",
                "SMTP_PASSWORD",
                "SMTP_FROM",
                "APP_PUBLIC_URL",
            )
            val configured = keys.mapNotNull { environment[it]?.takeIf(String::isNotBlank) }
            if (configured.isEmpty()) return null
            require(configured.size == keys.size) {
                "Configure SMTP_HOST, SMTP_USERNAME, SMTP_PASSWORD, SMTP_FROM, and APP_PUBLIC_URL together."
            }

            val port = (environment["SMTP_PORT"] ?: "587").toIntOrNull()
                ?.takeIf { it in 1..65535 }
                ?: throw IllegalArgumentException("SMTP_PORT must be between 1 and 65535.")
            val publicUrl = environment.getValue("APP_PUBLIC_URL").trimEnd('/')
            val uri = URI(publicUrl)
            val localHttp = uri.scheme == "http" &&
                uri.host?.lowercase() in setOf("localhost", "127.0.0.1", "::1")
            require(uri.scheme == "https" || localHttp) {
                "APP_PUBLIC_URL must use HTTPS, except for a loopback development URL."
            }
            require(!uri.host.isNullOrBlank() && uri.userInfo == null) {
                "APP_PUBLIC_URL must be an absolute URL without embedded credentials."
            }

            return PasswordResetMailer(
                host = environment.getValue("SMTP_HOST"),
                port = port,
                username = environment.getValue("SMTP_USERNAME"),
                password = environment.getValue("SMTP_PASSWORD"),
                from = environment.getValue("SMTP_FROM"),
                publicUrl = publicUrl,
            )
        }
    }
}
