package com.familygrid.security

import org.mindrot.jbcrypt.BCrypt

class PasswordHasher {
    fun hash(password: String): String = BCrypt.hashpw(password, BCrypt.gensalt(BCRYPT_COST))

    fun verify(password: String, passwordHash: String): Boolean =
        BCrypt.checkpw(password, passwordHash)

    companion object {
        const val MAX_PASSWORD_BYTES = 72
        private const val BCRYPT_COST = 12
    }
}
