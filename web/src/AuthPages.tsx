import { useState, type FormEvent, type ReactNode } from 'react'
import { Link, useLocation, useNavigate, useSearchParams } from 'react-router-dom'
import { useAuth } from './auth-context'
import { requestPasswordReset, resetPassword } from './api'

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

function getErrorMessage(cause: unknown) {
  return cause instanceof Error ? cause.message : 'Something went wrong. Please try again.'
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
            <button
              className="auth-password-toggle"
              type="button"
              aria-label={showPassword ? 'Hide password' : 'Show password'}
              aria-pressed={showPassword}
              onClick={() => setShowPassword((visible) => !visible)}
            >
              {showPassword ? 'Hide' : 'Show'}
            </button>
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
          <input
            type="password"
            autoComplete="new-password"
            minLength={12}
            required
            value={password}
            onChange={(event) => setPassword(event.target.value)}
          />
          <span className="auth-help">12 characters minimum; 72 UTF-8 bytes maximum.</span>
        </label>
        <label className="auth-field">
          Confirm password
          <input
            type="password"
            autoComplete="new-password"
            minLength={12}
            required
            value={confirmPassword}
            onChange={(event) => setConfirmPassword(event.target.value)}
          />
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
          <input
            type="password"
            autoComplete="new-password"
            minLength={12}
            required
            value={password}
            onChange={(event) => setPassword(event.target.value)}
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
