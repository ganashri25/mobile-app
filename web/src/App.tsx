import { useEffect, useState, type FormEvent, type ReactNode } from 'react'
import { Link, Navigate, Route, Routes, useLocation, useNavigate, useParams } from 'react-router-dom'
import { Pressable, Text } from 'react-native-web'
import {
  ApiError,
  addFamilyMember,
  createFamily,
  deleteFamilyMember,
  getUserFacingError,
  getFamily,
  getFamilies,
  getFamilyMember,
  getFamilyMembers,
  updateFamilyMember,
  type Family,
  type FamilyMember,
} from './api'
import {
  FamilyDashboardPage,
  FamilyFeatureNav,
  FamilyFeaturePage,
} from './DashboardPages'
import { AuthProvider } from './AuthContext'
import { useAuth } from './auth-context'
import { ForgotPasswordPage, LoginPage, ResetPasswordPage, SignupPage } from './AuthPages'
import { ProfilePage, SettingsPage } from './AccountPages'
import { MemberBrandSizesPage } from './MemberBrandSizesPage'
import { MemberMeasurementsPage } from './MemberMeasurementsPage'
import { colors } from './theme'
import './App.css'

function SecondaryAction({
  label,
  onPress,
}: {
  label: string
  onPress: () => void
}) {
  return (
    <Pressable
      accessibilityRole="button"
      onPress={onPress}
      style={{
        minHeight: 44,
        display: 'flex',
        flexDirection: 'row',
        alignItems: 'center',
        justifyContent: 'center',
        gap: 9,
        marginTop: 7,
        paddingHorizontal: 15,
        borderWidth: 1,
        borderStyle: 'solid',
        borderColor: colors.teal,
        borderRadius: 11,
        backgroundColor: colors.teal,
        cursor: 'pointer',
      }}
    >
      <RefreshIcon />
      <Text style={{ color: colors.cream, fontSize: 13, fontWeight: '600' }}>
        {label}
      </Text>
    </Pressable>
  )
}

function GridMark() {
  return (
    <svg aria-hidden="true" className="brand-mark" viewBox="0 0 40 40">
      <rect x="2" y="2" width="36" height="36" rx="12" fill={colors.mint} />
      <path
        d="M12 12h6v6h-6zm10 0h6v6h-6zm-10 10h6v6h-6zm10 0h6v6h-6z"
        fill={colors.navy}
      />
    </svg>
  )
}

function PeopleIcon() {
  return (
    <svg aria-hidden="true" className="feature-icon" viewBox="0 0 32 32">
      <circle cx="12" cy="10" r="4" />
      <path d="M4.5 25v-2a7.5 7.5 0 0 1 15 0v2zM22 7a4 4 0 0 1 0 7.7m2 3.1a7 7 0 0 1 3.5 6v1.2H23" />
    </svg>
  )
}

function ArrowIcon() {
  return (
    <svg aria-hidden="true" className="button-icon" viewBox="0 0 20 20">
      <path d="M3.5 10h12m-5-5 5 5-5 5" />
    </svg>
  )
}

function RefreshIcon() {
  return (
    <svg aria-hidden="true" className="button-icon" viewBox="0 0 20 20">
      <path
        d="M16 8a6.2 6.2 0 0 0-10.7-2L3.5 8M3.5 4v4h4m-3.5 4a6.2 6.2 0 0 0 10.7 2l1.8-2M16.5 16v-4h-4"
        stroke={colors.cream}
      />
    </svg>
  )
}

function HomePage() {
  const { auth } = useAuth()
  return (
    <main className="page home-page">
      <div className="hero-panel">
        <div className="hero-copy">
          <span className="eyebrow">A LITTLE CLOSER, EVERY DAY</span>
          <h1 className="hero-title">Your family, in sync.</h1>
          <p className="hero-description">
            One welcoming space for the people, plans and little moments that make
            a family.
          </p>
          <Link className="primary-link" to={auth ? '/family' : '/signup'}>
            <span className="primary-link-label">
              {auth ? 'Open your family spaces' : 'Get started'}
            </span>
            <ArrowIcon />
          </Link>
          <span className="hero-footnote">Made for your everyday together.</span>
        </div>
        <div className="family-preview">
          <div className="preview-heading">
            <div>
              <span className="preview-kicker">A PLACE TO BEGIN</span>
              <span className="preview-title">Your family space</span>
            </div>
            <PeopleIcon />
          </div>
          <p className="body-copy">
            Create a real family space, then keep the people and details that
            matter together.
          </p>
          <div className="preview-note">
            <PeopleIcon />
            <span className="preview-note-text">A welcoming place for your everyday together.</span>
          </div>
        </div>
        <div className="hero-sparkle sparkle-one" />
        <div className="hero-sparkle sparkle-two" />
      </div>

      <div className="welcome-row">
        <div className="welcome-icon">
          <PeopleIcon />
        </div>
        <div className="welcome-copy">
          <span className="section-kicker">A SPACE THAT FEELS LIKE YOURS</span>
          <h2 className="section-title">Together is a lovely place to be.</h2>
          <p className="section-description">
            Start with your family. Keep the people and plans that matter close
            at hand.
          </p>
        </div>
      </div>
    </main>
  )
}

function FamilyPage() {
  const { familyId = '' } = useParams()
  return <FamilyDashboardPage key={familyId} familyId={familyId} />
}

function FamilyMemberMeasurementsRoute() {
  const { familyId = '', memberId = '' } = useParams()
  const parsedMemberId = Number(memberId)
  if (!Number.isSafeInteger(parsedMemberId) || parsedMemberId <= 0) {
    return <NotFoundPage />
  }
  return (
    <MemberMeasurementsPage
      key={`${familyId}-${parsedMemberId}`}
      familyId={familyId}
      memberId={parsedMemberId}
    />
  )
}

function FamilyMemberBrandSizesRoute() {
  const { familyId = '', memberId = '' } = useParams()
  const parsedMemberId = Number(memberId)
  if (!Number.isSafeInteger(parsedMemberId) || parsedMemberId <= 0) {
    return <NotFoundPage />
  }
  return (
    <MemberBrandSizesPage
      key={`${familyId}-${parsedMemberId}`}
      familyId={familyId}
      memberId={parsedMemberId}
    />
  )
}

function FamilySectionPage() {
  const { familyId = '', section = '' } = useParams()
  if (section === 'members') {
    return <FamilyContent key={familyId} familyId={familyId} />
  }
  if (section === 'sizes' || section === 'brands' || section === 'purchases') {
    return <FamilyFeaturePage key={`${familyId}-${section}`} familyId={familyId} feature={section} />
  }
  return <NotFoundPage />
}

function FamilyLanding() {
  const { auth, signOut } = useAuth()
  const location = useLocation()
  const [families, setFamilies] = useState<Family[] | null>(null)
  const [error, setError] = useState('')
  const [name, setName] = useState('')
  const [busy, setBusy] = useState(false)
  const [reload, setReload] = useState(0)
  const navigate = useNavigate()

  useEffect(() => {
    if (!auth) return
    const controller = new AbortController()
    getFamilies(auth.token, controller.signal)
      .then(setFamilies)
      .catch((cause: unknown) => {
        if (!controller.signal.aborted) {
          if (cause instanceof ApiError && cause.status === 401) {
            void signOut().then(() => {
              navigate('/login', {
                replace: true,
                state: { notice: 'Your session expired. Please sign in again.' },
              })
            })
            return
          }
          setError(getUserFacingError(cause, 'Could not load your families. Please try again.'))
        }
      })
    return () => controller.abort()
  }, [auth, navigate, reload, signOut])

  async function create(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    if (!auth) return
    const familyName = name.trim()
    if (!familyName) {
      setError('Enter a family name.')
      return
    }
    setBusy(true)
    setError('')
    try {
      const family = await createFamily(auth.token, familyName)
      navigate(`/family/${family.id}`)
    } catch (cause) {
      setError(getUserFacingError(cause, 'Could not create your family. Please try again.'))
    } finally {
      setBusy(false)
    }
  }

  return (
    <main className="page family-page">
      <span className="eyebrow eyebrow-teal">YOUR HOME BASE</span>
      <h1 className="section-title">Your families</h1>
      <p className="section-description">Choose a family space or create one to get started.</p>
      {(location.state as { notice?: string } | null)?.notice && (
        <p className="auth-notice" role="status">
          {(location.state as { notice: string }).notice}
        </p>
      )}
      {error && <p className="auth-notice auth-notice-error" role="alert">{error}</p>}
      {families === null && !error && (
        <section className="status-card" aria-live="polite">
          <span className="loading-dot" />
          <p className="body-copy">Loading your family spaces…</p>
        </section>
      )}
      {families && families.length > 0 && (
        <section className="members-panel">
          <div className="family-choice-list">
            {families.map((family) => (
              <Link className="family-choice" key={family.id} to={`/family/${family.id}`}>
                <span>{family.name}</span>
                <ArrowIcon />
              </Link>
            ))}
          </div>
        </section>
      )}
      {families && families.length === 0 && (
        <section className="members-panel">
          <h2 className="card-title">Create your first family space</h2>
          <form className="auth-form family-create-form" onSubmit={create}>
            <label className="auth-field">
              Family name
              <input
                maxLength={120}
                required
                value={name}
                onChange={(event) => setName(event.target.value)}
              />
            </label>
            <button className="auth-submit" type="submit" disabled={busy}>
              {busy ? 'Creating…' : 'Create family'}
            </button>
          </form>
        </section>
      )}
      {error && (
        <button className="auth-secondary" type="button" onClick={() => {
          setError('')
          setFamilies(null)
          setReload((value) => value + 1)
        }}>
          Try again
        </button>
      )}
    </main>
  )
}

type FamilyLoadState =
  | { status: 'loading' }
  | { status: 'loaded'; family: Family; members: FamilyMember[] }
  | { status: 'error'; message: string }

function FamilyContent({ familyId }: { familyId: string }) {
  const { auth, signOut } = useAuth()
  const navigate = useNavigate()
  const [state, setState] = useState<FamilyLoadState>({ status: 'loading' })
  const [attempt, setAttempt] = useState(0)
  const [showMemberForm, setShowMemberForm] = useState(false)
  const [memberName, setMemberName] = useState('')
  const [memberRelationship, setMemberRelationship] = useState('')
  const [memberError, setMemberError] = useState('')
  const [addingMember, setAddingMember] = useState(false)
  const [activeMember, setActiveMember] = useState<FamilyMember | null>(null)
  const [editingMemberId, setEditingMemberId] = useState<number | null>(null)
  const [savingMember, setSavingMember] = useState(false)
  const [deletingMemberId, setDeletingMemberId] = useState<number | null>(null)
  const [memberActionError, setMemberActionError] = useState('')

  useEffect(() => {
    const controller = new AbortController()
    if (!auth) return
    Promise.all([
      getFamily(familyId, auth.token, controller.signal),
      getFamilyMembers(familyId, auth.token, controller.signal),
    ])
      .then(([family, members]) => setState({ status: 'loaded', family, members }))
      .catch((cause: unknown) => {
        if (!controller.signal.aborted) {
          if (cause instanceof ApiError && cause.status === 401) {
            void signOut().then(() => {
              navigate('/login', {
                replace: true,
                state: { notice: 'Your session expired. Please sign in again.' },
              })
            })
            return
          }
          setState({
            status: 'error',
            message: getUserFacingError(cause),
          })
        }
      })

    return () => controller.abort()
  }, [auth, familyId, attempt, navigate, signOut])

  function retry() {
    setState({ status: 'loading' })
    setAttempt((current) => current + 1)
  }

  async function addMember(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    if (!auth) return
    const name = memberName.trim()
    const relationship = memberRelationship.trim()
    if (!name || !relationship) {
      setMemberError('Enter both a name and a relationship.')
      return
    }

    setAddingMember(true)
    setMemberError('')
    try {
      const member = await addFamilyMember(familyId, auth.token, { name, relationship })
      setState((current) =>
        current.status === 'loaded'
          ? { ...current, members: [...current.members, member] }
          : current,
      )
      setMemberName('')
      setMemberRelationship('')
      setShowMemberForm(false)
    } catch (cause) {
      if (cause instanceof ApiError && cause.status === 401) {
        await signOut()
        navigate('/login', {
          replace: true,
          state: { notice: 'Your session expired. Please sign in again.' },
        })
        return
      }
      setMemberError(getUserFacingError(cause, 'Could not add this family member. Please try again.'))
    } finally {
      setAddingMember(false)
    }
  }

  function startEditing(member: FamilyMember) {
    setActiveMember(null)
    setMemberActionError('')
    setEditingMemberId(member.id)
    setMemberName(member.name)
    setMemberRelationship(member.relationship)
    setShowMemberForm(true)
  }

  async function saveMember(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    if (!auth || editingMemberId === null) {
      await addMember(event)
      return
    }
    const name = memberName.trim()
    const relationship = memberRelationship.trim()
    if (!name || !relationship) {
      setMemberError('Enter both a name and a relationship.')
      return
    }
    setSavingMember(true)
    setMemberError('')
    try {
      const updated = await updateFamilyMember(
        familyId,
        editingMemberId,
        auth.token,
        { name, relationship },
      )
      setState((current) =>
        current.status === 'loaded'
          ? {
              ...current,
              members: current.members.map((member) =>
                member.id === updated.id ? updated : member,
              ),
            }
          : current,
      )
      setShowMemberForm(false)
      setEditingMemberId(null)
      setMemberName('')
      setMemberRelationship('')
    } catch (cause) {
      if (cause instanceof ApiError && cause.status === 401) {
        await signOut()
        navigate('/login', {
          replace: true,
          state: { notice: 'Your session expired. Please sign in again.' },
        })
        return
      }
      setMemberError(getUserFacingError(cause, 'Could not update this family member. Please try again.'))
    } finally {
      setSavingMember(false)
    }
  }

  async function viewMember(memberId: number) {
    if (!auth) return
    setMemberActionError('')
    try {
      setActiveMember(await getFamilyMember(familyId, memberId, auth.token))
    } catch (cause) {
      if (cause instanceof ApiError && cause.status === 401) {
        await signOut()
        navigate('/login', {
          replace: true,
          state: { notice: 'Your session expired. Please sign in again.' },
        })
        return
      }
      setMemberActionError(getUserFacingError(cause, 'Could not load this family member. Please try again.'))
    }
  }

  async function removeMember(member: FamilyMember) {
    if (
      !auth ||
      deletingMemberId !== null ||
      !window.confirm(
        `Delete ${member.name} from this family? This also removes their measurements and purchases.`,
      )
    ) {
      return
    }
    setMemberActionError('')
    setDeletingMemberId(member.id)
    try {
      await deleteFamilyMember(familyId, member.id, auth.token)
      setState((current) =>
        current.status === 'loaded'
          ? { ...current, members: current.members.filter((item) => item.id !== member.id) }
          : current,
      )
      if (activeMember?.id === member.id) setActiveMember(null)
    } catch (cause) {
      if (cause instanceof ApiError && cause.status === 401) {
        await signOut()
        navigate('/login', {
          replace: true,
          state: { notice: 'Your session expired. Please sign in again.' },
        })
        return
      }
      setMemberActionError(getUserFacingError(cause, 'Could not delete this family member. Please try again.'))
    } finally {
      setDeletingMemberId(null)
    }
  }

  function cancelMemberForm() {
    setShowMemberForm(false)
    setEditingMemberId(null)
    setMemberName('')
    setMemberRelationship('')
    setMemberError('')
  }

  const memberActionsBusy =
    addingMember || savingMember || deletingMemberId !== null

  return (
    <main className="page family-page">
      <Link className="back-link" to={`/family/${familyId}`}>
        <span aria-hidden="true">←</span> Back to dashboard
      </Link>
      <div className="family-heading">
        <div>
          <span className="eyebrow eyebrow-teal">YOUR HOME BASE</span>
          <h1 className="section-title family-title">
            {state.status === 'loaded' ? state.family.name : 'Family space'}
          </h1>
          <p className="section-description">
            The people who make your place home.
          </p>
        </div>
        <div className="family-heading-icon">
          <PeopleIcon />
        </div>
      </div>
      <FamilyFeatureNav familyId={familyId} active="members" />

      {state.status === 'loading' && (
        <section className="status-card" aria-live="polite">
          <span className="loading-dot" />
          <p className="body-copy">Bringing your family space together…</p>
        </section>
      )}
      {state.status === 'error' && (
        <section className="status-card error-card" aria-live="polite">
          <span className="status-icon coral-icon" aria-hidden="true">!</span>
          <div className="status-copy">
            <h2 className="card-title">We couldn’t load your family yet.</h2>
            <p className="body-copy">{state.message}</p>
            <p className="body-copy">
              Check that the Familygrid API and PostgreSQL are running, then try
              again.
            </p>
            <SecondaryAction label="Try again" onPress={retry} />
          </div>
        </section>
      )}
      {state.status === 'loaded' && (
        <section className="members-panel">
          <div className="members-panel-heading">
            <div>
              <span className="section-kicker">YOUR PEOPLE</span>
              <h2 className="card-title">
                {state.members.length} {state.members.length === 1 ? 'member' : 'members'}
              </h2>
            </div>
            <button
              className="auth-secondary add-member-button"
              type="button"
              disabled={memberActionsBusy}
              onClick={() => {
                if (showMemberForm) {
                  cancelMemberForm()
                } else {
                  setMemberError('')
                  setEditingMemberId(null)
                  setMemberName('')
                  setMemberRelationship('')
                  setShowMemberForm(true)
                }
              }}
            >
              {showMemberForm ? 'Cancel' : 'Add member'}
            </button>
          </div>
          {memberActionError && (
            <p className="auth-notice auth-notice-error" role="alert">{memberActionError}</p>
          )}
          {state.members.length === 0 ? (
            <p className="body-copy">There aren’t any members here yet.</p>
          ) : (
            <div className="member-list">
              {state.members.map((member, index) => (
                <div key={member.id} className="member-card">
                  <div className={`member-avatar ${index % 2 === 0 ? 'avatar-coral' : 'avatar-mint'}`}>
                    <span className="member-avatar-text">
                      {member.name.trim().charAt(0).toUpperCase() || '?'}
                    </span>
                  </div>
                  <div className="member-details">
                    <span className="member-name">{member.name}</span>
                    <span className="member-role">{member.relationship}</span>
                  </div>
                  <div className="member-actions">
                    <button type="button" disabled={memberActionsBusy} onClick={() => void viewMember(member.id)}>View</button>
                    <Link
                      className="measurement-link"
                      aria-label={`Measurements for ${member.name}`}
                      to={`/family/${familyId}/members/${member.id}/measurements`}
                    >
                      Measurements
                    </Link>
                    <Link
                      className="measurement-link"
                      aria-label={`Brand sizes for ${member.name}`}
                      to={`/family/${familyId}/members/${member.id}/sizes`}
                    >
                      Brand sizes
                    </Link>
                    {member.membershipRole !== 'owner' && (
                      <>
                        <button type="button" disabled={memberActionsBusy} onClick={() => startEditing(member)}>Edit</button>
                        <button type="button" disabled={memberActionsBusy} className="member-delete-button" onClick={() => void removeMember(member)}>Delete</button>
                      </>
                    )}
                  </div>
                </div>
              ))}
            </div>
          )}
          {activeMember && (
            <section className="member-detail" aria-label="Family member details">
              <div>
                <span className="section-kicker">MEMBER DETAILS</span>
                <h3 className="card-title">{activeMember.name}</h3>
                <p className="body-copy">{activeMember.relationship}</p>
              </div>
              <button type="button" onClick={() => setActiveMember(null)}>Close</button>
            </section>
          )}
          {showMemberForm && (
            <form className="auth-form add-member-form" onSubmit={(event) => void saveMember(event)}>
              <label className="auth-field">
                Name
                <input
                  autoComplete="off"
                  maxLength={120}
                  required
                  value={memberName}
                  onChange={(event) => setMemberName(event.target.value)}
                />
              </label>
              <label className="auth-field">
                Relationship
                <input
                  autoComplete="off"
                  maxLength={80}
                  required
                  value={memberRelationship}
                  onChange={(event) => setMemberRelationship(event.target.value)}
                />
              </label>
              {memberError && (
                <p className="auth-notice auth-notice-error" role="alert">
                  {memberError}
                </p>
              )}
              <button
                className="auth-submit"
                type="submit"
                disabled={addingMember || savingMember || deletingMemberId !== null}
              >
                {addingMember || savingMember
                  ? editingMemberId === null ? 'Adding member…' : 'Saving changes…'
                  : editingMemberId === null ? 'Save member' : 'Save changes'}
              </button>
            </form>
          )}
          <div className="refresh-members">
            <SecondaryAction label="Refresh family" onPress={retry} />
          </div>
        </section>
      )}
      <div className="family-footer">
        <span className="footer-accent" />
        <p className="body-copy">Good things grow when you’re together.</p>
      </div>
    </main>
  )
}

function NotFoundPage() {
  return (
    <main className="page not-found-page">
      <div className="not-found-icon">
        <GridMark />
      </div>
      <span className="section-kicker">A LITTLE DETOUR</span>
      <h1 className="section-title">This page isn’t in your grid.</h1>
      <p className="section-description">
        Let’s take you back to your family’s home base.
      </p>
      <Link className="primary-link not-found-link" to="/">
        <span className="primary-link-label">Back to Familygrid</span>
        <ArrowIcon />
      </Link>
    </main>
  )
}

export default function App() {
  return (
    <AuthProvider>
      <AppContent />
    </AuthProvider>
  )
}

function ProtectedRoute({ children }: { children: ReactNode }) {
  const { auth } = useAuth()
  const location = useLocation()
  return auth
    ? children
    : <Navigate to="/login" replace state={{ from: location }} />
}

function AppContent() {
  const { auth, signOut } = useAuth()
  const navigate = useNavigate()

  async function handleSignOut() {
    const revoked = await signOut()
    navigate('/login', {
      replace: true,
      state: {
        notice: revoked
          ? 'You have signed out.'
          : 'You are signed out on this browser, but the server could not revoke the token. It will expire within one hour.',
      },
    })
  }

  return (
    <div className="app-shell">
      <header className="topbar">
        <Link aria-label="Familygrid home" className="brand-link" to="/">
          <GridMark />
          <span className="brand-name">familygrid</span>
        </Link>
        <div className="topbar-note">
          <span className="topbar-dot" />
          <span className="topbar-note-text">A little closer, every day</span>
        </div>
        <div className="topbar-actions">
          {auth ? (
            <>
              <Link className="topbar-family-link" to="/family">
                <span className="topbar-family-label">My families</span>
                <ArrowIcon />
              </Link>
              <Link className="topbar-signin" to="/profile">Profile</Link>
              <Link className="topbar-signin" to="/settings">Settings</Link>
              <button className="topbar-signout" type="button" onClick={() => void handleSignOut()}>
                Sign out
              </button>
            </>
          ) : (
            <>
              <Link className="topbar-signin" to="/login">Sign in</Link>
              <Link className="topbar-family-link" to="/signup">
                <span className="topbar-family-label">Create account</span>
                <ArrowIcon />
              </Link>
            </>
          )}
        </div>
      </header>
      <Routes>
        <Route path="/" element={<HomePage />} />
        <Route path="/login" element={<LoginPage />} />
        <Route path="/signup" element={<SignupPage />} />
        <Route path="/forgot-password" element={<ForgotPasswordPage />} />
        <Route path="/reset-password" element={<ResetPasswordPage />} />
        <Route path="/profile" element={<ProtectedRoute><ProfilePage /></ProtectedRoute>} />
        <Route path="/settings" element={<ProtectedRoute><SettingsPage /></ProtectedRoute>} />
        <Route path="/family" element={<ProtectedRoute><FamilyLanding /></ProtectedRoute>} />
        <Route
          path="/family/:familyId"
          element={<ProtectedRoute><FamilyPage /></ProtectedRoute>}
        />
        <Route
          path="/family/:familyId/members/:memberId/measurements"
          element={<ProtectedRoute><FamilyMemberMeasurementsRoute /></ProtectedRoute>}
        />
        <Route
          path="/family/:familyId/members/:memberId/sizes"
          element={<ProtectedRoute><FamilyMemberBrandSizesRoute /></ProtectedRoute>}
        />
        <Route
          path="/family/:familyId/:section"
          element={<ProtectedRoute><FamilySectionPage /></ProtectedRoute>}
        />
        <Route path="*" element={<NotFoundPage />} />
      </Routes>
      <footer className="site-footer">
        <div className="footer-brand">
          <GridMark />
          <span className="footer-brand-name">familygrid</span>
        </div>
        <span className="footer-copy">Made for your everyday together.</span>
        <span className="footer-heart" aria-label="Made with care">
          <span className="footer-heart-text">♥</span>
        </span>
      </footer>
    </div>
  )
}
