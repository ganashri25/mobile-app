import { createContext, useContext } from 'react'
import type { UserProfile } from './api'

export type AuthState = {
  token: string
  user: UserProfile
}

export type AuthContextValue = {
  auth: AuthState | null
  signIn: (email: string, password: string) => Promise<void>
  signUp: (email: string, displayName: string, password: string) => Promise<void>
  signOut: () => Promise<boolean>
}

export const AuthContext = createContext<AuthContextValue | null>(null)

export function useAuth() {
  const context = useContext(AuthContext)
  if (!context) throw new Error('useAuth must be used within AuthProvider.')
  return context
}
