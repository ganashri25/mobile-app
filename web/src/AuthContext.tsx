import { useCallback, useEffect, useMemo, useState, type ReactNode } from 'react'
import * as api from './api'
import {
  AuthContext,
  defaultSettings,
  type AuthContextValue,
  type AuthState,
} from './auth-context'

export function AuthProvider({ children }: { children: ReactNode }) {
  const [auth, setAuth] = useState<AuthState | null>(null)
  const [settings, setSettings] = useState<api.UserSettings>(defaultSettings)

  useEffect(() => {
    const root = document.documentElement
    if (settings.themeMode === 'system') {
      root.removeAttribute('data-theme')
    } else {
      root.setAttribute('data-theme', settings.themeMode)
    }
  }, [settings.themeMode])

  const loadSettingsForToken = useCallback(async (token: string) => {
    try {
      const loaded = await api.getSettings(token)
      setSettings(loaded)
      return loaded
    } catch {
      setSettings(defaultSettings)
      return defaultSettings
    }
  }, [])

  const signIn = useCallback(async (email: string, password: string) => {
    const result = await api.login(email, password)
    setAuth({ token: result.accessToken, user: result.user })
    await loadSettingsForToken(result.accessToken)
  }, [loadSettingsForToken])

  const signUp = useCallback(async (
    email: string,
    displayName: string,
    password: string,
  ) => {
    const result = await api.register(email, displayName, password)
    setAuth({ token: result.accessToken, user: result.user })
    await loadSettingsForToken(result.accessToken)
  }, [loadSettingsForToken])

  const signOut = useCallback(async () => {
    const current = auth
    setAuth(null)
    setSettings(defaultSettings)
    if (!current) return true
    try {
      await api.logout(current.token)
      return true
    } catch (cause) {
      return cause instanceof api.ApiError && cause.status === 401
    }
  }, [auth])

  const clearSession = useCallback(() => {
    setAuth(null)
    setSettings(defaultSettings)
  }, [])

  const updateUser = useCallback((user: api.UserProfile) => {
    setAuth((current) => {
      if (!current) return current
      const previous = current.user
      const unchanged =
        previous.id === user.id &&
        previous.email === user.email &&
        previous.displayName === user.displayName &&
        previous.createdAt === user.createdAt &&
        previous.updatedAt === user.updatedAt
      return unchanged ? current : { ...current, user }
    })
  }, [])

  const refreshSettings = useCallback(async () => {
    if (!auth) return defaultSettings
    const loaded = await api.getSettings(auth.token)
    setSettings(loaded)
    return loaded
  }, [auth])

  const updateSettings = useCallback(async (input: api.UpdateUserSettingsInput) => {
    if (!auth) throw new Error('Sign in before updating your settings.')
    const updated = await api.updateSettings(auth.token, input)
    setSettings(updated)
    return updated
  }, [auth])

  const value = useMemo<AuthContextValue>(
    () => ({
      auth,
      settings,
      signIn,
      signUp,
      signOut,
      clearSession,
      updateUser,
      refreshSettings,
      updateSettings,
    }),
    [
      auth,
      clearSession,
      refreshSettings,
      settings,
      signIn,
      signOut,
      signUp,
      updateSettings,
      updateUser,
    ],
  )

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>
}
