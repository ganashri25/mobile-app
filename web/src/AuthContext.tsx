import { useMemo, useState, type ReactNode } from 'react'
import * as api from './api'
import { AuthContext, type AuthContextValue, type AuthState } from './auth-context'

export function AuthProvider({ children }: { children: ReactNode }) {
  const [auth, setAuth] = useState<AuthState | null>(null)

  const value = useMemo<AuthContextValue>(
    () => ({
      auth,
      async signIn(email, password) {
        const result = await api.login(email, password)
        setAuth({ token: result.accessToken, user: result.user })
      },
      async signUp(email, displayName, password) {
        const result = await api.register(email, displayName, password)
        setAuth({ token: result.accessToken, user: result.user })
      },
      async signOut() {
        const current = auth
        setAuth(null)
        if (!current) return true
        try {
          await api.logout(current.token)
          return true
        } catch (cause) {
          return cause instanceof api.ApiError && cause.status === 401
        }
      },
    }),
    [auth],
  )

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>
}
