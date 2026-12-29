import { useEffect, useState, type FormEvent } from 'react'
import { Link, useNavigate } from 'react-router-dom'
import {
  ApiError,
  createBrand,
  createMemberBrandSize,
  deleteMemberBrandSize,
  getUserFacingError,
  getBrands,
  getFamilyMember,
  getMemberBrandSizes,
  updateMemberBrandSize,
  type Brand,
  type FamilyMember,
  type MemberBrandSize,
} from './api'
import { useAuth } from './auth-context'

type SizesState =
  | { status: 'loading' }
  | {
      status: 'loaded'
      member: FamilyMember
      brands: Brand[]
      sizes: MemberBrandSize[]
    }
  | { status: 'error'; message: string }

type SizeDraft = {
  brandId: string
  category: string
  sizeSystem: string
  label: string
}

function sortMemberSizes(sizes: MemberBrandSize[]) {
  return [...sizes].sort(
    (left, right) =>
      left.brandName.localeCompare(right.brandName) ||
      left.category.localeCompare(right.category) ||
      left.sizeSystem.localeCompare(right.sizeSystem),
  )
}

export function MemberBrandSizesPage({
  familyId,
  memberId,
}: {
  familyId: string
  memberId: number
}) {
  const { auth, signOut } = useAuth()
  const navigate = useNavigate()
  const [state, setState] = useState<SizesState>({ status: 'loading' })
  const [reload, setReload] = useState(0)
  const [showSizeForm, setShowSizeForm] = useState(false)
  const [showBrandForm, setShowBrandForm] = useState(false)
  const [editingId, setEditingId] = useState<number | null>(null)
  const [draft, setDraft] = useState<SizeDraft>({
    brandId: '',
    category: '',
    sizeSystem: '',
    label: '',
  })
  const [brandName, setBrandName] = useState('')
  const [formError, setFormError] = useState('')
  const [actionError, setActionError] = useState('')
  const [notice, setNotice] = useState('')
  const [saving, setSaving] = useState(false)
  const [savingBrand, setSavingBrand] = useState(false)
  const [deletingId, setDeletingId] = useState<number | null>(null)

  useEffect(() => {
    if (!auth) return
    const controller = new AbortController()
    Promise.all([
      getFamilyMember(familyId, memberId, auth.token, controller.signal),
      getBrands(auth.token, controller.signal),
      getMemberBrandSizes(familyId, memberId, auth.token, controller.signal),
    ])
      .then(([member, brands, sizes]) => {
        setState({
          status: 'loaded',
          member,
          brands,
          sizes: sortMemberSizes(sizes),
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
          message: getUserFacingError(cause, 'Could not load saved sizes. Please try again.'),
        })
      })
    return () => controller.abort()
  }, [auth, familyId, memberId, navigate, reload, signOut])

  function retry() {
    setState({ status: 'loading' })
    setReload((current) => current + 1)
  }

  function startAdding() {
    if (state.status !== 'loaded' || state.brands.length === 0) return
    setEditingId(null)
    setDraft({
      brandId: String(state.brands[0].id),
      category: 'clothing',
      sizeSystem: 'standard',
      label: '',
    })
    setFormError('')
    setNotice('')
    setShowSizeForm(true)
  }

  function startEditing(size: MemberBrandSize) {
    setEditingId(size.id)
    setDraft({
      brandId: String(size.brandId),
      category: size.category,
      sizeSystem: size.sizeSystem,
      label: size.label,
    })
    setFormError('')
    setNotice('')
    setShowSizeForm(true)
  }

  async function saveSize(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    if (!auth || state.status !== 'loaded') return
    const brandId = Number(draft.brandId)
    const category = draft.category.trim()
    const sizeSystem = draft.sizeSystem.trim()
    const label = draft.label.trim()
    if (!Number.isSafeInteger(brandId) || brandId <= 0) {
      setFormError('Choose a brand.')
      return
    }
    if (!category || !sizeSystem || !label) {
      setFormError('Enter a category, size system, and size label.')
      return
    }
    setSaving(true)
    setFormError('')
    setActionError('')
    try {
      const input = { brandId, category, sizeSystem, label }
      if (editingId === null) {
        const created = await createMemberBrandSize(
          familyId,
          memberId,
          auth.token,
          input,
        )
        setState((current) =>
          current.status === 'loaded'
            ? { ...current, sizes: sortMemberSizes([...current.sizes, created]) }
            : current,
        )
        setNotice('Brand size saved.')
      } else {
        const updated = await updateMemberBrandSize(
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
                sizes: sortMemberSizes(
                  current.sizes.map((size) =>
                    size.id === updated.id ? updated : size,
                  ),
                ),
              }
            : current,
        )
        setNotice('Brand size updated.')
      }
      setShowSizeForm(false)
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
        getUserFacingError(cause, 'Could not save this brand size. Please try again.'),
      )
    } finally {
      setSaving(false)
    }
  }

  async function addBrand(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    if (!auth || state.status !== 'loaded') return
    const name = brandName.trim()
    if (!name) {
      setActionError('Enter a brand name.')
      return
    }
    const existing = state.brands.find(
      (brand) => brand.name.toLocaleLowerCase() === name.toLocaleLowerCase(),
    )
    if (existing) {
      setEditingId(null)
      setDraft({
        brandId: String(existing.id),
        category: 'clothing',
        sizeSystem: 'standard',
        label: '',
      })
      setShowBrandForm(false)
      setShowSizeForm(true)
      setNotice(`${existing.name} is already available. Add its size below.`)
      setActionError('')
      return
    }
    setSavingBrand(true)
    setActionError('')
    try {
      const brand = await createBrand(auth.token, name)
      setState((current) =>
        current.status === 'loaded'
          ? { ...current, brands: [...current.brands, brand] }
          : current,
      )
      setEditingId(null)
      setDraft({
        brandId: String(brand.id),
        category: 'clothing',
        sizeSystem: 'standard',
        label: '',
      })
      setBrandName('')
      setShowBrandForm(false)
      setShowSizeForm(true)
      setNotice(`${brand.name} added. Enter its size details below.`)
    } catch (cause) {
      if (cause instanceof ApiError && cause.status === 401) {
        await signOut()
        navigate('/login', {
          replace: true,
          state: { notice: 'Your session expired. Please sign in again.' },
        })
        return
      }
      setActionError(getUserFacingError(cause, 'Could not add this brand. Please try again.'))
    } finally {
      setSavingBrand(false)
    }
  }

  async function removeSize(size: MemberBrandSize) {
    if (
      !auth ||
      deletingId !== null ||
      !window.confirm(
        `Delete ${size.brandName} ${size.label} (${size.category}) from ${state.status === 'loaded' ? state.member.name : 'this family member'}?`,
      )
    ) {
      return
    }
    setDeletingId(size.id)
    setActionError('')
    setNotice('')
    try {
      await deleteMemberBrandSize(familyId, memberId, size.id, auth.token)
      setState((current) =>
        current.status === 'loaded'
          ? { ...current, sizes: current.sizes.filter((item) => item.id !== size.id) }
          : current,
      )
      setNotice('Brand size deleted.')
    } catch (cause) {
      if (cause instanceof ApiError && cause.status === 401) {
        await signOut()
        navigate('/login', {
          replace: true,
          state: { notice: 'Your session expired. Please sign in again.' },
        })
        return
      }
      setActionError(getUserFacingError(cause, 'Could not delete this brand size. Please try again.'))
    } finally {
      setDeletingId(null)
    }
  }

  function cancelSizeForm() {
    setShowSizeForm(false)
    setEditingId(null)
    setFormError('')
  }

  const busy = saving || savingBrand || deletingId !== null

  return (
    <main className="page family-page member-sizes-page">
      <Link className="back-link" to={`/family/${familyId}/members`}>
        <span aria-hidden="true">←</span> Back to family members
      </Link>
      {state.status === 'loading' && (
        <section className="status-card" aria-live="polite">
          <span className="loading-dot" />
          <p className="body-copy">Loading this family member’s brand sizes…</p>
        </section>
      )}
      {state.status === 'error' && (
        <section className="status-card error-card" role="alert">
          <div className="status-copy">
            <h1 className="card-title">We couldn’t load these brand sizes.</h1>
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
              <span className="eyebrow eyebrow-teal">SAVED BRAND SIZES</span>
              <h1 className="section-title family-title">{state.member.name}</h1>
              <p className="section-description">
                Save the right fit for each brand, category, and size system.
              </p>
            </div>
            <div className="family-heading-icon" aria-hidden="true">Aa</div>
          </header>
          <section className="members-panel">
            <div className="members-panel-heading">
              <div>
                <span className="section-kicker">THIS MEMBER’S FIT</span>
                <h2 className="card-title">
                  {state.sizes.length} {state.sizes.length === 1 ? 'saved size' : 'saved sizes'}
                </h2>
              </div>
              <div className="member-size-header-actions">
                <button
                  className="auth-secondary add-member-button"
                  type="button"
                  disabled={busy}
                  onClick={() => {
                    setActionError('')
                    setEditingId(null)
                    setShowBrandForm((open) => !open)
                    setShowSizeForm(false)
                  }}
                >
                  {showBrandForm ? 'Cancel brand' : 'Add brand'}
                </button>
                <button
                  className="auth-submit add-member-button"
                  type="button"
                  disabled={busy || state.brands.length === 0}
                  onClick={showSizeForm ? cancelSizeForm : startAdding}
                >
                  {showSizeForm ? 'Cancel size' : 'Add size'}
                </button>
              </div>
            </div>
            {notice && <p className="auth-notice" role="status">{notice}</p>}
            {actionError && (
              <p className="auth-notice auth-notice-error" role="alert">{actionError}</p>
            )}
            {state.brands.length === 0 && !showBrandForm && (
              <p className="body-copy">
                Add a brand before saving a size for {state.member.name}.
              </p>
            )}
            {showBrandForm && (
              <form className="auth-form member-size-form" onSubmit={(event) => void addBrand(event)}>
                <label className="auth-field">
                  Brand name
                  <input
                    autoComplete="off"
                    maxLength={120}
                    required
                    value={brandName}
                    onChange={(event) => setBrandName(event.target.value)}
                    placeholder="For example, Northstar"
                  />
                </label>
                <button className="auth-submit" type="submit" disabled={savingBrand}>
                  {savingBrand ? 'Adding brand…' : 'Save brand'}
                </button>
              </form>
            )}
            {state.sizes.length === 0 ? (
              <p className="body-copy">
                No brand sizes saved yet. Add one to keep {state.member.name}’s fit handy.
              </p>
            ) : (
              <div className="member-size-list">
                {state.sizes.map((size) => (
                  <article className="member-size-card" key={size.id}>
                    <div className="measurement-details">
                      <span className="section-kicker">{size.brandName}</span>
                      <h3 className="card-title">{size.label}</h3>
                      <p className="measurement-date">
                        {size.category} · {size.sizeSystem}
                      </p>
                    </div>
                    <div className="measurement-actions">
                      <button type="button" disabled={busy} onClick={() => startEditing(size)}>
                        Edit
                      </button>
                      <button
                        className="measurement-delete-button"
                        type="button"
                        disabled={busy}
                        onClick={() => void removeSize(size)}
                      >
                        {deletingId === size.id ? 'Deleting…' : 'Delete'}
                      </button>
                    </div>
                  </article>
                ))}
              </div>
            )}
            {showSizeForm && (
              <form className="auth-form member-size-form" onSubmit={(event) => void saveSize(event)}>
                <h3 className="card-title">
                  {editingId === null ? 'Add a brand size' : 'Edit brand size'}
                </h3>
                <label className="auth-field">
                  Brand
                  <select
                    required
                    value={draft.brandId}
                    onChange={(event) =>
                      setDraft((current) => ({ ...current, brandId: event.target.value }))
                    }
                  >
                    {state.brands.map((brand) => (
                      <option key={brand.id} value={brand.id}>{brand.name}</option>
                    ))}
                  </select>
                </label>
                <div className="measurement-input-row">
                  <label className="auth-field">
                    Category
                    <input
                      autoComplete="off"
                      maxLength={80}
                      required
                      value={draft.category}
                      onChange={(event) =>
                        setDraft((current) => ({ ...current, category: event.target.value }))
                      }
                      placeholder="clothing"
                    />
                  </label>
                  <label className="auth-field">
                    Size system
                    <input
                      autoComplete="off"
                      maxLength={40}
                      required
                      value={draft.sizeSystem}
                      onChange={(event) =>
                        setDraft((current) => ({ ...current, sizeSystem: event.target.value }))
                      }
                      placeholder="standard"
                    />
                  </label>
                </div>
                <label className="auth-field">
                  Size label
                  <input
                    autoComplete="off"
                    maxLength={40}
                    required
                    value={draft.label}
                    onChange={(event) =>
                      setDraft((current) => ({ ...current, label: event.target.value }))
                    }
                    placeholder="For example, 4T or 110 cm"
                  />
                </label>
                {formError && (
                  <p className="auth-notice auth-notice-error" role="alert">{formError}</p>
                )}
                <button className="auth-submit" type="submit" disabled={saving}>
                  {saving
                    ? 'Saving…'
                    : editingId === null
                      ? 'Save brand size'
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
