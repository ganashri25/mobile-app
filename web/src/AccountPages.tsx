import { useEffect, useState, type FormEvent } from 'react'
import { Link, useNavigate } from 'react-router-dom'
import {
  ApiError,
  changePassword,
  deleteAccount,
  getUserFacingError,
  getProfile,
  updateProfile,
  type UserProfile,
} from './api'
import { useAuth } from './auth-context'

function formatDateTime(raw?: string) {
  if (!raw) return ''
  const parsed = new Date(raw)
  if (Number.isNaN(parsed.getTime())) return raw
  return parsed.toLocaleString()
}

export function ProfilePage() {
  const { auth, signOut, clearSession, updateUser } = useAuth()
  const navigate = useNavigate()
  const [profile, setProfile] = useState<UserProfile | null>(auth?.user ?? null)
  const [displayName, setDisplayName] = useState(auth?.user.displayName ?? '')
  const [currentPassword, setCurrentPassword] = useState('')
  const [newPassword, setNewPassword] = useState('')
  const [confirmPassword, setConfirmPassword] = useState('')

  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const [notice, setNotice] = useState('')
  const [savingProfile, setSavingProfile] = useState(false)
  const [savingPassword, setSavingPassword] = useState(false)
  const [deleting, setDeleting] = useState(false)

  useEffect(() => {
    if (!auth) return
    const controller = new AbortController()
    getProfile(auth.token, controller.signal)
      .then((loaded) => {
        setProfile(loaded)
        setDisplayName(loaded.displayName)
        setError('')
        updateUser(loaded)
      })
      .catch((cause: unknown) => {
        if (controller.signal.aborted) return
        if (cause instanceof ApiError && cause.status === 401) {
          void signOut().then(() => {
            navigate('/login', {
              replace: true,
              state: { notice: 'Your session expired. Please sign in again.' },
            })
          })
          return
        }
        setError(getUserFacingError(cause, 'Could not load your profile. Please try again.'))
      })
      .finally(() => {
        if (!controller.signal.aborted) setLoading(false)
      })
    return () => controller.abort()
  }, [auth, navigate, signOut, updateUser])

  async function handleSaveProfile(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    if (!auth) return
    const nextName = displayName.trim()
    if (!nextName) {
      setError('Enter a display name.')
      return
    }
    setSavingProfile(true)
    setError('')
    setNotice('')
    try {
      const updated = await updateProfile(auth.token, nextName)
      setProfile(updated)
      setDisplayName(updated.displayName)
      updateUser(updated)
      setNotice('Profile updated.')
    } catch (cause) {
      if (cause instanceof ApiError && cause.status === 401) {
        await signOut()
        navigate('/login', {
          replace: true,
          state: { notice: 'Your session expired. Please sign in again.' },
        })
        return
      }
      setError(getUserFacingError(cause, 'Could not update your profile. Please try again.'))
    } finally {
      setSavingProfile(false)
    }
  }

  async function handleChangePassword(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    if (!auth) return
    if (newPassword.length < 12) {
      setError('New password must be at least 12 characters.')
      return
    }
    if (newPassword === currentPassword) {
      setError('New password must be different from your current password.')
      return
    }
    if (newPassword !== confirmPassword) {
      setError('Passwords do not match.')
      return
    }
    setSavingPassword(true)
    setError('')
    setNotice('')
    try {
      const response = await changePassword(auth.token, currentPassword, newPassword)
      setCurrentPassword('')
      setNewPassword('')
      setConfirmPassword('')
      setNotice(response.message)
      const refreshed = await getProfile(auth.token)
      setProfile(refreshed)
      updateUser(refreshed)
    } catch (cause) {
      if (
        cause instanceof ApiError &&
        cause.status === 401 &&
        cause.code !== 'invalid_current_password'
      ) {
        await signOut()
        navigate('/login', {
          replace: true,
          state: { notice: 'Your session expired. Please sign in again.' },
        })
        return
      }
      setError(getUserFacingError(cause, 'Could not change your password. Please try again.'))
    } finally {
      setSavingPassword(false)
    }
  }

  async function handleDeleteAccount() {
    if (
      !auth ||
      deleting ||
      !window.confirm(
        'Permanently delete your account, active sessions, saved preferences, and any family spaces owned solely by you? This action cannot be undone.',
      )
    ) {
      return
    }
    setDeleting(true)
    setError('')
    setNotice('')
    try {
      await deleteAccount(auth.token)
      clearSession()
      navigate('/', {
        replace: true,
        state: { notice: 'Your account has been permanently deleted.' },
      })
    } catch (cause) {
      if (cause instanceof ApiError && cause.status === 401) {
        clearSession()
        navigate('/login', {
          replace: true,
          state: { notice: 'Your session expired. Please sign in again.' },
        })
        return
      }
      setError(getUserFacingError(cause, 'Could not delete your account. Please try again.'))
      setDeleting(false)
    }
  }

  const busy = savingProfile || savingPassword || deleting
  const initial = profile?.displayName.trim().charAt(0).toUpperCase() || '?'

  return (
    <main className="page family-page">
      <div className="account-nav-row">
        <Link className="back-link" to="/family">
          <span aria-hidden="true">←</span> Back to your families
        </Link>
        <Link className="dashboard-view-link" to="/settings">
          Settings
        </Link>
      </div>
      <span className="eyebrow eyebrow-teal">YOUR ACCOUNT</span>
      <h1 className="section-title">Profile</h1>
      <p className="section-description">
        View and update your Familygrid account information.
      </p>

      {error && <p className="auth-notice auth-notice-error" role="alert">{error}</p>}
      {notice && <p className="auth-notice" role="status">{notice}</p>}

      {loading && !profile ? (
        <section className="status-card" aria-live="polite">
          <span className="loading-dot" />
          <p className="body-copy">Loading your profile…</p>
        </section>
      ) : profile ? (
        <div className="account-grid">
          <section className="members-panel account-summary-card">
            <div className="account-avatar" aria-hidden="true">{initial}</div>
            <div>
              <h2 className="card-title">{profile.displayName}</h2>
              <p className="body-copy">{profile.email}</p>
              <p className="body-copy account-meta">
                Account ID #{profile.id}
                {profile.createdAt ? ` · Created ${formatDateTime(profile.createdAt)}` : ''}
                {profile.updatedAt ? ` · Updated ${formatDateTime(profile.updatedAt)}` : ''}
              </p>
            </div>
          </section>

          <section className="members-panel">
            <h2 className="card-title">Edit profile</h2>
            <form className="auth-form" onSubmit={(event) => void handleSaveProfile(event)}>
              <label className="auth-field">
                Display name
                <input
                  maxLength={80}
                  required
                  value={displayName}
                  onChange={(event) => setDisplayName(event.target.value)}
                />
              </label>
              <div className="account-actions-row">
                <button className="auth-submit" type="submit" disabled={busy}>
                  {savingProfile ? 'Saving…' : 'Save profile'}
                </button>
                <button
                  className="auth-secondary"
                  type="button"
                  disabled={busy}
                  onClick={() => setDisplayName(profile.displayName)}
                >
                  Reset
                </button>
              </div>
            </form>
          </section>

          <section className="members-panel">
            <h2 className="card-title">Change password</h2>
            <p className="body-copy">Use at least 12 characters for your new password.</p>
            <form className="auth-form" onSubmit={(event) => void handleChangePassword(event)}>
              <label className="auth-field">
                Current password
                <input
                  type="password"
                  autoComplete="current-password"
                  required
                  value={currentPassword}
                  onChange={(event) => setCurrentPassword(event.target.value)}
                />
              </label>
              <label className="auth-field">
                New password
                <input
                  type="password"
                  autoComplete="new-password"
                  minLength={12}
                  required
                  value={newPassword}
                  onChange={(event) => setNewPassword(event.target.value)}
                />
              </label>
              <label className="auth-field">
                Confirm new password
                <input
                  type="password"
                  autoComplete="new-password"
                  minLength={12}
                  required
                  value={confirmPassword}
                  onChange={(event) => setConfirmPassword(event.target.value)}
                />
              </label>
              <button className="auth-submit" type="submit" disabled={busy}>
                {savingPassword ? 'Updating…' : 'Update password'}
              </button>
            </form>
          </section>

          <section className="members-panel account-danger-card">
            <h2 className="card-title account-danger-title">Delete account</h2>
            <p className="body-copy">
              Permanently delete your account, active sessions, saved preferences,
              and any family spaces owned solely by you. This cannot be undone.
            </p>
            <button
              className="account-danger-button"
              type="button"
              disabled={busy}
              onClick={() => void handleDeleteAccount()}
            >
              {deleting ? 'Deleting account…' : 'Delete account'}
            </button>
          </section>
        </div>
      ) : null}
    </main>
  )
}

export function SettingsPage() {
  const {
    auth,
    settings,
    signOut,
    clearSession,
    updateUser,
    refreshSettings,
    updateSettings,
  } = useAuth()
  const navigate = useNavigate()

  const [displayName, setDisplayName] = useState(auth?.user.displayName ?? '')
  const [currentPassword, setCurrentPassword] = useState('')
  const [newPassword, setNewPassword] = useState('')
  const [confirmPassword, setConfirmPassword] = useState('')

  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const [notice, setNotice] = useState('')
  const [savingAccount, setSavingAccount] = useState(false)
  const [savingPassword, setSavingPassword] = useState(false)
  const [savingPrefs, setSavingPrefs] = useState(false)
  const [deleting, setDeleting] = useState(false)

  useEffect(() => {
    if (!auth) return
    let active = true
    Promise.all([getProfile(auth.token), refreshSettings()])
      .then(([profile]) => {
        if (!active) return
        setDisplayName(profile.displayName)
        setError('')
        updateUser(profile)
      })
      .catch((cause: unknown) => {
        if (!active) return
        if (cause instanceof ApiError && cause.status === 401) {
          void signOut().then(() => {
            navigate('/login', {
              replace: true,
              state: { notice: 'Your session expired. Please sign in again.' },
            })
          })
          return
        }
        setError(getUserFacingError(cause, 'Could not load your settings. Please try again.'))
      })
      .finally(() => {
        if (active) setLoading(false)
      })
    return () => {
      active = false
    }
  }, [auth, navigate, refreshSettings, signOut, updateUser])

  async function handleSaveAccount(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    if (!auth) return
    const nextName = displayName.trim()
    if (!nextName) {
      setError('Enter a display name.')
      return
    }
    setSavingAccount(true)
    setError('')
    setNotice('')
    try {
      const updated = await updateProfile(auth.token, nextName)
      setDisplayName(updated.displayName)
      updateUser(updated)
      setNotice('Account updated.')
    } catch (cause) {
      if (cause instanceof ApiError && cause.status === 401) {
        await signOut()
        navigate('/login', {
          replace: true,
          state: { notice: 'Your session expired. Please sign in again.' },
        })
        return
      }
      setError(getUserFacingError(cause, 'Could not update your account. Please try again.'))
    } finally {
      setSavingAccount(false)
    }
  }

  async function handleChangePassword(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    if (!auth) return
    if (newPassword.length < 12) {
      setError('New password must be at least 12 characters.')
      return
    }
    if (newPassword === currentPassword) {
      setError('New password must be different from your current password.')
      return
    }
    if (newPassword !== confirmPassword) {
      setError('Passwords do not match.')
      return
    }
    setSavingPassword(true)
    setError('')
    setNotice('')
    try {
      const response = await changePassword(auth.token, currentPassword, newPassword)
      setCurrentPassword('')
      setNewPassword('')
      setConfirmPassword('')
      setNotice(response.message)
    } catch (cause) {
      if (
        cause instanceof ApiError &&
        cause.status === 401 &&
        cause.code !== 'invalid_current_password'
      ) {
        await signOut()
        navigate('/login', {
          replace: true,
          state: { notice: 'Your session expired. Please sign in again.' },
        })
        return
      }
      setError(getUserFacingError(cause, 'Could not change your password. Please try again.'))
    } finally {
      setSavingPassword(false)
    }
  }

  async function handlePrefUpdate(
    patch: Parameters<typeof updateSettings>[0],
    successMessage: string,
  ) {
    setSavingPrefs(true)
    setError('')
    setNotice('')
    try {
      await updateSettings(patch)
      setNotice(successMessage)
    } catch (cause) {
      if (cause instanceof ApiError && cause.status === 401) {
        await signOut()
        navigate('/login', {
          replace: true,
          state: { notice: 'Your session expired. Please sign in again.' },
        })
        return
      }
      setError(getUserFacingError(cause, 'Could not save this setting. Please try again.'))
    } finally {
      setSavingPrefs(false)
    }
  }

  async function handleDeleteAccount() {
    if (
      !auth ||
      deleting ||
      !window.confirm(
        'Permanently delete your account, active sessions, saved preferences, and any family spaces owned solely by you? This action cannot be undone.',
      )
    ) {
      return
    }
    setDeleting(true)
    setError('')
    setNotice('')
    try {
      await deleteAccount(auth.token)
      clearSession()
      navigate('/', {
        replace: true,
        state: { notice: 'Your account has been permanently deleted.' },
      })
    } catch (cause) {
      if (cause instanceof ApiError && cause.status === 401) {
        clearSession()
        navigate('/login', {
          replace: true,
          state: { notice: 'Your session expired. Please sign in again.' },
        })
        return
      }
      setError(getUserFacingError(cause, 'Could not delete your account. Please try again.'))
      setDeleting(false)
    }
  }

  const busy = savingAccount || savingPassword || savingPrefs || deleting

  return (
    <main className="page family-page">
      <div className="account-nav-row">
        <Link className="back-link" to="/family">
          <span aria-hidden="true">←</span> Back to your families
        </Link>
        <Link className="dashboard-view-link" to="/profile">
          View profile
        </Link>
      </div>
      <span className="eyebrow eyebrow-teal">PREFERENCES</span>
      <h1 className="section-title">Settings</h1>
      <p className="section-description">
        Manage your account, password, notifications, measurement units, and theme.
      </p>

      {error && <p className="auth-notice auth-notice-error" role="alert">{error}</p>}
      {notice && <p className="auth-notice" role="status">{notice}</p>}

      {loading ? (
        <section className="status-card" aria-live="polite">
          <span className="loading-dot" />
          <p className="body-copy">Loading your settings…</p>
        </section>
      ) : (
        <div className="account-grid">
          <section className="members-panel">
            <h2 className="card-title">Account</h2>
            {auth && (
              <p className="body-copy account-meta">
                {auth.user.email} · ID #{auth.user.id}
              </p>
            )}
            <form className="auth-form" onSubmit={(event) => void handleSaveAccount(event)}>
              <label className="auth-field">
                Display name
                <input
                  maxLength={80}
                  required
                  value={displayName}
                  onChange={(event) => setDisplayName(event.target.value)}
                />
              </label>
              <div className="account-actions-row">
                <button className="auth-submit" type="submit" disabled={busy}>
                  {savingAccount ? 'Saving…' : 'Save account'}
                </button>
                <button
                  className="auth-secondary"
                  type="button"
                  disabled={busy}
                  onClick={() => setDisplayName(auth?.user.displayName ?? '')}
                >
                  Reset
                </button>
              </div>
            </form>
          </section>

          <section className="members-panel">
            <h2 className="card-title">Password</h2>
            <p className="body-copy">Use at least 12 characters for your new password.</p>
            <form className="auth-form" onSubmit={(event) => void handleChangePassword(event)}>
              <label className="auth-field">
                Current password
                <input
                  type="password"
                  autoComplete="current-password"
                  required
                  value={currentPassword}
                  onChange={(event) => setCurrentPassword(event.target.value)}
                />
              </label>
              <label className="auth-field">
                New password
                <input
                  type="password"
                  autoComplete="new-password"
                  minLength={12}
                  required
                  value={newPassword}
                  onChange={(event) => setNewPassword(event.target.value)}
                />
              </label>
              <label className="auth-field">
                Confirm new password
                <input
                  type="password"
                  autoComplete="new-password"
                  minLength={12}
                  required
                  value={confirmPassword}
                  onChange={(event) => setConfirmPassword(event.target.value)}
                />
              </label>
              <button className="auth-submit" type="submit" disabled={busy}>
                {savingPassword ? 'Updating…' : 'Update password'}
              </button>
            </form>
          </section>

          <section className="members-panel">
            <h2 className="card-title">Notifications</h2>
            <div className="settings-toggle-list">
              <label className="settings-toggle-row">
                <span>
                  <strong>Push notifications</strong>
                  <small>Updates about family activity and saved sizes.</small>
                </span>
                <input
                  type="checkbox"
                  checked={settings.notificationsEnabled}
                  disabled={busy}
                  onChange={(event) =>
                    void handlePrefUpdate(
                      { notificationsEnabled: event.target.checked },
                      event.target.checked
                        ? 'Push notifications enabled.'
                        : 'Push notifications disabled.',
                    )
                  }
                />
              </label>
              <label className="settings-toggle-row">
                <span>
                  <strong>Email notifications</strong>
                  <small>Account and security emails.</small>
                </span>
                <input
                  type="checkbox"
                  checked={settings.emailNotifications}
                  disabled={busy}
                  onChange={(event) =>
                    void handlePrefUpdate(
                      { emailNotifications: event.target.checked },
                      event.target.checked
                        ? 'Email notifications enabled.'
                        : 'Email notifications disabled.',
                    )
                  }
                />
              </label>
            </div>
          </section>

          <section className="members-panel">
            <h2 className="card-title">Measurement units</h2>
            <p className="body-copy">Preferred unit used for family measurements.</p>
            <div className="segmented-row" role="group" aria-label="Measurement units">
              {(['cm', 'in'] as const).map((unit) => (
                <button
                  key={unit}
                  type="button"
                  disabled={busy}
                  aria-pressed={settings.measurementUnit === unit}
                  className={`segmented-button ${settings.measurementUnit === unit ? 'segmented-button-active' : ''}`}
                  onClick={() => {
                    if (settings.measurementUnit === unit) return
                    void handlePrefUpdate(
                      { measurementUnit: unit },
                      `Measurement unit saved (${unit.toUpperCase()}).`,
                    )
                  }}
                >
                  {unit === 'cm' ? 'Metric (cm)' : 'Imperial (in)'}
                </button>
              ))}
            </div>
          </section>

          <section className="members-panel">
            <h2 className="card-title">Theme</h2>
            <p className="body-copy">Choose how Familygrid looks on this browser.</p>
            <div className="segmented-row" role="group" aria-label="Theme">
              {(['system', 'light', 'dark'] as const).map((mode) => (
                <button
                  key={mode}
                  type="button"
                  disabled={busy}
                  aria-pressed={settings.themeMode === mode}
                  className={`segmented-button ${settings.themeMode === mode ? 'segmented-button-active' : ''}`}
                  onClick={() => {
                    if (settings.themeMode === mode) return
                    void handlePrefUpdate(
                      { themeMode: mode },
                      `Theme updated to ${mode}.`,
                    )
                  }}
                >
                  {mode === 'system' ? 'System' : mode === 'light' ? 'Light' : 'Dark'}
                </button>
              ))}
            </div>
          </section>

          <section className="members-panel account-danger-card">
            <h2 className="card-title account-danger-title">Delete account</h2>
            <p className="body-copy">
              Permanently delete your account, active sessions, saved preferences,
              and any family spaces owned solely by you. This cannot be undone.
            </p>
            <button
              className="account-danger-button"
              type="button"
              disabled={busy}
              onClick={() => void handleDeleteAccount()}
            >
              {deleting ? 'Deleting account…' : 'Delete account'}
            </button>
          </section>
        </div>
      )}
    </main>
  )
}
