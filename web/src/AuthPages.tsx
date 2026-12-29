import { useState, type FormEvent, type ReactNode } from 'react'
import { Link, useLocation, useNavigate, useSearchParams } from 'react-router-dom'
import { useAuth } from './auth-context'
import { getUserFacingError, requestPasswordReset, resetPassword } from './api'

function AuthPanel({
  eyebrow,
  title,
  description,
  children,
}: {
  eyebrow: string
  title: string
  description: string
  children: ReactNode
}) {
  return (
    <main className="page auth-page">
      <section className="auth-panel" aria-labelledby="auth-title">
        <span className="section-kicker">{eyebrow}</span>
        <h1 id="auth-title" className="section-title">{title}</h1>
        <p className="section-description">{description}</p>
        {children}
      </section>
    </main>
  )
}

function AuthNotice({ message, error = false }: { message: string; error?: boolean }) {
  return (
    <p className={`auth-notice ${error ? 'auth-notice-error' : ''}`} role={error ? 'alert' : 'status'}>
      {message}
    </p>
  )
}

function ErrorMessage({ message }: { message: string }) {
  return <AuthNotice message={message} error />
}

function PasswordVisibilityToggle({
  visible,
  label,
  onToggle,
}: {
  visible: boolean
  label: string
  onToggle: () => void
}) {
  return (
    <button
      className="auth-password-toggle"
      type="button"
      aria-label={`${visible ? 'Hide' : 'Show'} ${label}`}
      aria-pressed={visible}
      onClick={onToggle}
    >
      <svg aria-hidden="true" viewBox="0 0 24 24">
        {visible ? (
          <>
            <path d="m3 3 18 18" />
            <path d="M10.6 10.6a2 2 0 0 0 2.8 2.8" />
            <path d="M9.9 5.2A10.8 10.8 0 0 1 12 5c5.2 0 8.8 4.5 9.8 6.1a1.6 1.6 0 0 1 0 1.8 15 15 0 0 1-3.1 3.4" />
            <path d="M6.2 6.2A15.1 15.1 0 0 0 2.2 11a1.7 1.7 0 0 0 0 2c1 1.6 4.6 6 9.8 6a10.7 10.7 0 0 0 3.1-.5" />
          </>
        ) : (
          <>
            <path d="M2.2 12s3.6-6 9.8-6 9.8 6 9.8 6-3.6 6-9.8 6-9.8-6-9.8-6Z" />
            <circle cx="12" cy="12" r="2.5" />
          </>
        )}
      </svg>
    </button>
  )
}

function getErrorMessage(cause: unknown) {
  return getUserFacingError(cause)
}

export function LoginPage() {
  const { signIn } = useAuth()
  const navigate = useNavigate()
  const location = useLocation()
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [showPassword, setShowPassword] = useState(false)
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)
  const notice = (location.state as { notice?: string } | null)?.notice
  const destination =
    (location.state as { from?: { pathname?: string } } | null)?.from?.pathname ?? '/family'

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    setError('')
    setBusy(true)
    try {
      await signIn(email.trim(), password)
      navigate(destination, {
        replace: true,
        state: { notice: 'You are signed in.' },
      })
    } catch (cause) {
      setError(getErrorMessage(cause))
    } finally {
      setBusy(false)
    }
  }

  return (
    <AuthPanel
      eyebrow="WELCOME BACK"
      title="Sign in to your family space."
      description="Use the email and password connected to your Familygrid account."
    >
      {notice && <AuthNotice message={notice} />}
      <form className="auth-form" onSubmit={submit}>
        <label className="auth-field">
          Email
          <input
            type="email"
            autoComplete="email"
            required
            value={email}
            onChange={(event) => setEmail(event.target.value)}
          />
        </label>
        <label className="auth-field">
          Password
          <span className="auth-password-control">
            <input
              type={showPassword ? 'text' : 'password'}
              autoComplete="current-password"
              required
              value={password}
              onChange={(event) => setPassword(event.target.value)}
            />
            <PasswordVisibilityToggle
              visible={showPassword}
              label="password"
              onToggle={() => setShowPassword((visible) => !visible)}
            />
          </span>
        </label>
        <div className="auth-inline-link">
          <Link to="/forgot-password">Forgot your password?</Link>
        </div>
        {error && <ErrorMessage message={error} />}
        <button className="auth-submit" type="submit" disabled={busy}>
          {busy ? 'Signing in…' : 'Sign in'}
        </button>
      </form>
      <p className="auth-switch">
        New to Familygrid? <Link to="/signup">Create an account</Link>
      </p>
    </AuthPanel>
  )
}

export function SignupPage() {
  const { signUp } = useAuth()
  const navigate = useNavigate()
  const location = useLocation()
  const [displayName, setDisplayName] = useState('')
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [confirmPassword, setConfirmPassword] = useState('')
  const [showPassword, setShowPassword] = useState(false)
  const [showConfirmPassword, setShowConfirmPassword] = useState(false)
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)
  const destination =
    (location.state as { from?: { pathname?: string } } | null)?.from?.pathname ?? '/family'

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    setError('')
    if (password !== confirmPassword) {
      setError('The passwords do not match.')
      return
    }
    if (new TextEncoder().encode(password).length > 72) {
      setError('Password must be no more than 72 UTF-8 bytes.')
      return
    }
    setBusy(true)
    try {
      await signUp(email.trim(), displayName.trim(), password)
      navigate(destination, {
        replace: true,
        state: { notice: 'Your account has been created and you are signed in.' },
      })
    } catch (cause) {
      setError(getErrorMessage(cause))
    } finally {
      setBusy(false)
    }
  }

  return (
    <AuthPanel
      eyebrow="MAKE ROOM FOR TOGETHER"
      title="Create your Familygrid account."
      description="Your account is created securely by Familygrid. Use at least 12 characters for your password."
    >
      <form className="auth-form" onSubmit={submit}>
        <label className="auth-field">
          Your name
          <input
            autoComplete="name"
            maxLength={80}
            required
            value={displayName}
            onChange={(event) => setDisplayName(event.target.value)}
          />
        </label>
        <label className="auth-field">
          Email
          <input
            type="email"
            autoComplete="email"
            required
            value={email}
            onChange={(event) => setEmail(event.target.value)}
          />
        </label>
        <label className="auth-field">
          Password
          <span className="auth-password-control">
            <input
              type={showPassword ? 'text' : 'password'}
              autoComplete="new-password"
              minLength={12}
              required
              value={password}
              onChange={(event) => setPassword(event.target.value)}
            />
            <PasswordVisibilityToggle
              visible={showPassword}
              label="password"
              onToggle={() => setShowPassword((visible) => !visible)}
            />
          </span>
          <span className="auth-help">12 characters minimum; 72 UTF-8 bytes maximum.</span>
        </label>
        <label className="auth-field">
          Confirm password
          <span className="auth-password-control">
            <input
              type={showConfirmPassword ? 'text' : 'password'}
              autoComplete="new-password"
              minLength={12}
              required
              value={confirmPassword}
              onChange={(event) => setConfirmPassword(event.target.value)}
            />
            <PasswordVisibilityToggle
              visible={showConfirmPassword}
              label="confirm password"
              onToggle={() => setShowConfirmPassword((visible) => !visible)}
            />
          </span>
        </label>
        {error && <ErrorMessage message={error} />}
        <button className="auth-submit" type="submit" disabled={busy}>
          {busy ? 'Creating account…' : 'Create account'}
        </button>
      </form>
      <p className="auth-switch">
        Already have an account? <Link to="/login">Sign in</Link>
      </p>
    </AuthPanel>
  )
}

export function ForgotPasswordPage() {
  const [email, setEmail] = useState('')
  const [message, setMessage] = useState('')
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    setMessage('')
    setError('')
    setBusy(true)
    try {
      const result = await requestPasswordReset(email.trim())
      setMessage(result.message)
    } catch (cause) {
      setError(getErrorMessage(cause))
    } finally {
      setBusy(false)
    }
  }

  return (
    <AuthPanel
      eyebrow="ACCOUNT RECOVERY"
      title="Forgot your password?"
      description="Enter your account email. If it matches an account, we’ll email a one-time reset link."
    >
      <form className="auth-form" onSubmit={submit}>
        <label className="auth-field">
          Email
          <input
            type="email"
            autoComplete="email"
            required
            value={email}
            onChange={(event) => setEmail(event.target.value)}
          />
        </label>
        {message && <AuthNotice message={message} />}
        {error && <ErrorMessage message={error} />}
        <button className="auth-submit" type="submit" disabled={busy}>
          {busy ? 'Sending…' : 'Send reset link'}
        </button>
      </form>
      <p className="auth-switch">
        Remembered your password? <Link to="/login">Back to sign in</Link>
      </p>
    </AuthPanel>
  )
}

export function ResetPasswordPage() {
  const { signOut } = useAuth()
  const [searchParams] = useSearchParams()
  const token =
    searchParams.get('token') ??
    new URLSearchParams(window.location.hash.slice(1)).get('token') ??
    ''
  const navigate = useNavigate()
  const [password, setPassword] = useState('')
  const [confirmPassword, setConfirmPassword] = useState('')
  const [showPassword, setShowPassword] = useState(false)
  const [showConfirmPassword, setShowConfirmPassword] = useState(false)
  const [message, setMessage] = useState('')
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    setMessage('')
    setError('')
    if (!token) {
      setError('This reset link is missing its one-time token. Request another link.')
      return
    }
    if (password !== confirmPassword) {
      setError('The passwords do not match.')
      return
    }
    if (new TextEncoder().encode(password).length > 72) {
      setError('Password must be no more than 72 UTF-8 bytes.')
      return
    }
    setBusy(true)
    try {
      const result = await resetPassword(token, password)
      await signOut()
      setMessage(result.message)
      setPassword('')
      setConfirmPassword('')
    } catch (cause) {
      setError(getErrorMessage(cause))
    } finally {
      setBusy(false)
    }
  }

  return (
    <AuthPanel
      eyebrow="SECURE YOUR ACCOUNT"
      title="Choose a new password."
      description="Reset links work once and expire after 15 minutes. Your other sessions will be signed out."
    >
      <form className="auth-form" onSubmit={submit}>
        <label className="auth-field">
          New password
          <span className="auth-password-control">
            <input
              type={showPassword ? 'text' : 'password'}
              autoComplete="new-password"
              minLength={12}
              required
              value={password}
              onChange={(event) => setPassword(event.target.value)}
            />
            <PasswordVisibilityToggle
              visible={showPassword}
              label="password"
              onToggle={() => setShowPassword((visible) => !visible)}
            />
          </span>
        </label>
        <label className="auth-field">
          Confirm new password
          <span className="auth-password-control">
            <input
              type={showConfirmPassword ? 'text' : 'password'}
              autoComplete="new-password"
              minLength={12}
              required
              value={confirmPassword}
              onChange={(event) => setConfirmPassword(event.target.value)}
            />
            <PasswordVisibilityToggle
              visible={showConfirmPassword}
              label="confirm password"
              onToggle={() => setShowConfirmPassword((visible) => !visible)}
            />
          </span>
        </label>
        {message && (
          <div>
            <AuthNotice message={message} />
            <button
              className="auth-secondary"
              type="button"
              onClick={() => navigate('/login', { replace: true })}
            >
              Go to sign in
            </button>
          </div>
        )}
        {error && <ErrorMessage message={error} />}
        {!message && (
          <button className="auth-submit" type="submit" disabled={busy}>
            {busy ? 'Updating password…' : 'Set new password'}
          </button>
        )}
      </form>
      {!message && (
        <p className="auth-switch">
          Need a different link? <Link to="/forgot-password">Request password reset</Link>
        </p>
      )}
    </AuthPanel>
  )
}
