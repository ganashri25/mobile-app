package com.familygrid.security

import java.util.UUID

data class AuthenticatedUserPrincipal(
    val userId: Long,
    val tokenId: UUID,
)
