import { createContext, useContext } from 'react'
import type { UpdateUserSettingsInput, UserProfile, UserSettings } from './api'

export type AuthState = {
  token: string
  user: UserProfile
}

export type AuthContextValue = {
  auth: AuthState | null
  settings: UserSettings
  signIn: (email: string, password: string) => Promise<void>
  signUp: (email: string, displayName: string, password: string) => Promise<void>
  signOut: () => Promise<boolean>
  clearSession: () => void
  updateUser: (user: UserProfile) => void
  refreshSettings: () => Promise<UserSettings>
  updateSettings: (input: UpdateUserSettingsInput) => Promise<UserSettings>
}

export const defaultSettings: UserSettings = {
  notificationsEnabled: true,
  emailNotifications: true,
  measurementUnit: 'cm',
  themeMode: 'system',
}

export const AuthContext = createContext<AuthContextValue | null>(null)

export function useAuth() {
  const context = useContext(AuthContext)
  if (!context) throw new Error('useAuth must be used within AuthProvider.')
  return context
}
