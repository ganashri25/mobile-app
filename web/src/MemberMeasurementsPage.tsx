import { useEffect, useState, type FormEvent } from 'react'
import { Link, useNavigate } from 'react-router-dom'
import {
  addMemberMeasurement,
  ApiError,
  deleteMemberMeasurement,
  getUserFacingError,
  getFamilyMember,
  getMemberMeasurements,
  updateMemberMeasurement,
  type FamilyMember,
  type Measurement,
} from './api'
import { useAuth } from './auth-context'

type MeasurementsState =
  | { status: 'loading' }
  | { status: 'loaded'; member: FamilyMember; measurements: Measurement[] }
  | { status: 'error'; message: string }

type MeasurementDraft = {
  measurementType: string
  value: string
  unit: string
  measuredAt: string
}

function dateInputValue(value: string) {
  return new Date(value).toISOString().slice(0, 10)
}

function sortNewestFirst(measurements: Measurement[]) {
  return [...measurements].sort(
    (left, right) =>
      Date.parse(right.measuredAt) - Date.parse(left.measuredAt) ||
      right.id - left.id,
  )
}

export function MemberMeasurementsPage({
  familyId,
  memberId,
}: {
  familyId: string
  memberId: number
}) {
  const { auth, signOut } = useAuth()
  const navigate = useNavigate()
  const [state, setState] = useState<MeasurementsState>({ status: 'loading' })
  const [reload, setReload] = useState(0)
  const [showForm, setShowForm] = useState(false)
  const [editingId, setEditingId] = useState<number | null>(null)
  const [draft, setDraft] = useState<MeasurementDraft>({
    measurementType: '',
    value: '',
    unit: '',
    measuredAt: '',
  })
  const [formError, setFormError] = useState('')
  const [actionError, setActionError] = useState('')
  const [notice, setNotice] = useState('')
  const [saving, setSaving] = useState(false)
  const [deletingId, setDeletingId] = useState<number | null>(null)

  useEffect(() => {
    if (!auth) return
    const controller = new AbortController()
    Promise.all([
      getFamilyMember(familyId, memberId, auth.token, controller.signal),
      getMemberMeasurements(familyId, memberId, auth.token, controller.signal),
    ])
      .then(([member, measurements]) => {
        setState({
          status: 'loaded',
          member,
          measurements: sortNewestFirst(measurements),
        })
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
        setState({
          status: 'error',
          message: getUserFacingError(cause, 'Could not load measurements. Please try again.'),
        })
      })
    return () => controller.abort()
  }, [auth, familyId, memberId, navigate, reload, signOut])

  function retry() {
    setState({ status: 'loading' })
    setReload((current) => current + 1)
  }

  function startAdding() {
    setEditingId(null)
    setDraft({
      measurementType: '',
      value: '',
      unit: '',
      measuredAt: new Date().toISOString().slice(0, 10),
    })
    setFormError('')
    setNotice('')
    setShowForm(true)
  }

  function startEditing(measurement: Measurement) {
    setEditingId(measurement.id)
    setDraft({
      measurementType: measurement.measurementType,
      value: String(measurement.value),
      unit: measurement.unit,
      measuredAt: dateInputValue(measurement.measuredAt),
    })
    setFormError('')
    setNotice('')
    setShowForm(true)
  }

  async function saveMeasurement(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    if (!auth || state.status !== 'loaded') return
    const measurementType = draft.measurementType.trim()
    const unit = draft.unit.trim()
    const value = Number(draft.value)
    if (!measurementType || !unit || !draft.measuredAt) {
      setFormError('Enter a measurement type, value, unit, and date.')
      return
    }
    if (!Number.isFinite(value) || value <= 0 || value >= 1_000_000_000) {
      setFormError('Enter a value greater than zero and below 1,000,000,000.')
      return
    }

    const input = {
      measurementType,
      value,
      unit,
      measuredAt: new Date(`${draft.measuredAt}T12:00:00.000Z`).toISOString(),
    }
    setSaving(true)
    setFormError('')
    setActionError('')
    try {
      if (editingId === null) {
        const created = await addMemberMeasurement(
          familyId,
          memberId,
          auth.token,
          input,
        )
        setState((current) =>
          current.status === 'loaded'
            ? {
                ...current,
                measurements: sortNewestFirst([
                  created,
                  ...current.measurements,
                ]),
              }
            : current,
        )
        setNotice('Measurement added.')
      } else {
        const updated = await updateMemberMeasurement(
          familyId,
          memberId,
          editingId,
          auth.token,
          input,
        )
        setState((current) =>
          current.status === 'loaded'
            ? {
                ...current,
                measurements: sortNewestFirst(
                  current.measurements.map((item) =>
                    item.id === updated.id ? updated : item,
                  ),
                ),
              }
            : current,
        )
        setNotice('Measurement updated.')
      }
      setShowForm(false)
    } catch (cause) {
      if (cause instanceof ApiError && cause.status === 401) {
        await signOut()
        navigate('/login', {
          replace: true,
          state: { notice: 'Your session expired. Please sign in again.' },
        })
        return
      }
      setFormError(
        getUserFacingError(cause, 'Could not save this measurement. Please try again.'),
      )
    } finally {
      setSaving(false)
    }
  }

  async function removeMeasurement(measurement: Measurement) {
    if (
      !auth ||
      deletingId !== null ||
      !window.confirm(
        `Delete the ${measurement.measurementType} measurement (${measurement.value} ${measurement.unit})?`,
      )
    ) {
      return
    }
    setDeletingId(measurement.id)
    setActionError('')
    setNotice('')
    try {
      await deleteMemberMeasurement(
        familyId,
        memberId,
        measurement.id,
        auth.token,
      )
      setState((current) =>
        current.status === 'loaded'
          ? {
              ...current,
              measurements: current.measurements.filter(
                (item) => item.id !== measurement.id,
              ),
            }
          : current,
      )
      setNotice('Measurement deleted.')
    } catch (cause) {
      if (cause instanceof ApiError && cause.status === 401) {
        await signOut()
        navigate('/login', {
          replace: true,
          state: { notice: 'Your session expired. Please sign in again.' },
        })
        return
      }
      setActionError(
        getUserFacingError(cause, 'Could not delete this measurement. Please try again.'),
      )
    } finally {
      setDeletingId(null)
    }
  }

  function cancelForm() {
    setShowForm(false)
    setEditingId(null)
    setFormError('')
  }

  return (
    <main className="page family-page measurements-page">
      <Link className="back-link" to={`/family/${familyId}/members`}>
        <span aria-hidden="true">←</span> Back to family members
      </Link>
      {state.status === 'loading' && (
        <section className="status-card" aria-live="polite">
          <span className="loading-dot" />
          <p className="body-copy">Loading this family member’s measurements…</p>
        </section>
      )}
      {state.status === 'error' && (
        <section className="status-card error-card" role="alert">
          <div className="status-copy">
            <h1 className="card-title">We couldn’t load these measurements.</h1>
            <p className="body-copy">{state.message}</p>
            <button className="auth-secondary" type="button" onClick={retry}>
              Try again
            </button>
          </div>
        </section>
      )}
      {state.status === 'loaded' && (
        <>
          <header className="family-heading">
            <div>
              <span className="eyebrow eyebrow-teal">FAMILY MEASUREMENTS</span>
              <h1 className="section-title family-title">{state.member.name}</h1>
              <p className="section-description">
                Save and update measurements for {state.member.name}.
              </p>
            </div>
            <div className="family-heading-icon" aria-hidden="true">↕</div>
          </header>
          <section className="members-panel">
            <div className="members-panel-heading">
              <div>
                <span className="section-kicker">MEASUREMENT HISTORY</span>
                <h2 className="card-title">
                  {state.measurements.length}{' '}
                  {state.measurements.length === 1 ? 'measurement' : 'measurements'}
                </h2>
              </div>
              <button
                className="auth-secondary add-member-button"
                type="button"
                disabled={saving || deletingId !== null}
                onClick={showForm ? cancelForm : startAdding}
              >
                {showForm ? 'Cancel' : 'Add measurement'}
              </button>
            </div>
            {notice && <p className="auth-notice" role="status">{notice}</p>}
            {actionError && (
              <p className="auth-notice auth-notice-error" role="alert">{actionError}</p>
            )}
            {state.measurements.length === 0 ? (
              <p className="body-copy">
                No measurements saved yet. Add the first one for {state.member.name}.
              </p>
            ) : (
              <div className="measurement-list">
                {state.measurements.map((measurement) => (
                  <article className="measurement-card" key={measurement.id}>
                    <div className="measurement-details">
                      <h3 className="card-title">{measurement.measurementType}</h3>
                      <p className="measurement-value">
                        {measurement.value} <span>{measurement.unit}</span>
                      </p>
                      <p className="measurement-date">
                        Measured {new Date(measurement.measuredAt).toLocaleDateString()}
                      </p>
                      {measurement.note && (
                        <p className="body-copy">{measurement.note}</p>
                      )}
                    </div>
                    <div className="measurement-actions">
                      <button
                        type="button"
                        disabled={saving || deletingId !== null}
                        onClick={() => startEditing(measurement)}
                      >
                        Edit
                      </button>
                      <button
                        className="measurement-delete-button"
                        type="button"
                        disabled={saving || deletingId !== null}
                        onClick={() => void removeMeasurement(measurement)}
                      >
                        {deletingId === measurement.id ? 'Deleting…' : 'Delete'}
                      </button>
                    </div>
                  </article>
                ))}
              </div>
            )}
            {showForm && (
              <form className="auth-form measurement-form" onSubmit={(event) => void saveMeasurement(event)}>
                <h3 className="card-title">
                  {editingId === null ? 'Add a measurement' : 'Edit measurement'}
                </h3>
                <label className="auth-field">
                  Measurement
                  <input
                    autoComplete="off"
                    maxLength={80}
                    required
                    value={draft.measurementType}
                    onChange={(event) =>
                      setDraft((current) => ({
                        ...current,
                        measurementType: event.target.value,
                      }))
                    }
                    placeholder="For example, height"
                  />
                </label>
                <div className="measurement-input-row">
                  <label className="auth-field">
                    Value
                    <input
                      type="number"
                      min="0.001"
                      max="999999999.999"
                      step="0.001"
                      required
                      value={draft.value}
                      onChange={(event) =>
                        setDraft((current) => ({ ...current, value: event.target.value }))
                      }
                      placeholder="0"
                    />
                  </label>
                  <label className="auth-field">
                    Unit
                    <input
                      autoComplete="off"
                      maxLength={24}
                      required
                      value={draft.unit}
                      onChange={(event) =>
                        setDraft((current) => ({ ...current, unit: event.target.value }))
                      }
                      placeholder="cm, kg, in…"
                    />
                  </label>
                </div>
                <label className="auth-field">
                  Date measured
                  <input
                    type="date"
                    required
                    value={draft.measuredAt}
                    onChange={(event) =>
                      setDraft((current) => ({
                        ...current,
                        measuredAt: event.target.value,
                      }))
                    }
                  />
                </label>
                {formError && (
                  <p className="auth-notice auth-notice-error" role="alert">
                    {formError}
                  </p>
                )}
                <button className="auth-submit" type="submit" disabled={saving}>
                  {saving
                    ? 'Saving…'
                    : editingId === null
                      ? 'Save measurement'
                      : 'Save changes'}
                </button>
              </form>
            )}
          </section>
        </>
      )}
    </main>
  )
}
