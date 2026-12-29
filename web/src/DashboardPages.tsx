import { type FormEvent, useEffect, useState } from 'react'
import { Link, useNavigate } from 'react-router-dom'
import {
  ApiError,
  createBrand,
  createBrandSize,
  createFamilyNote,
  createFamilyPurchase,
  deleteBrand,
  deleteBrandSize,
  deleteFamilyNote,
  deleteFamilyPurchase,
  getBrandSizes,
  getBrands,
  getFamily,
  getFamilyMembers,
  getFamilyNotes,
  getFamilyPurchases,
  getUserFacingError,
  updateFamilyNote,
  updateFamilyPurchase,
  updateBrand,
  updateBrandSize,
  type Brand,
  type Family,
  type FamilyMember,
  type Note,
  type Purchase,
  type PurchaseInput,
  type Size,
  type SizeInput,
} from './api'
import { useAuth } from './auth-context'

type DashboardData = {
  family: Family
  members: FamilyMember[]
  brands: Brand[]
  sizes: Size[]
  purchases: Purchase[]
  notes: Note[]
}

type DashboardState =
  | { status: 'loading' }
  | { status: 'loaded'; data: DashboardData }
  | { status: 'error'; message: string }

type FeatureState =
  | { status: 'loading' }
  | { status: 'loaded'; data: DashboardData }
  | { status: 'error'; message: string }

function todayAsDateInput() {
  const today = new Date()
  return `${today.getFullYear()}-${String(today.getMonth() + 1).padStart(2, '0')}-${String(today.getDate()).padStart(2, '0')}`
}

const featureLinks = [
  { key: 'members', label: 'Family members' },
  { key: 'sizes', label: 'Saved sizes' },
  { key: 'brands', label: 'Brands' },
  { key: 'purchases', label: 'Purchases' },
] as const

export function FamilyFeatureNav({
  familyId,
  active,
}: {
  familyId: string
  active: 'dashboard' | (typeof featureLinks)[number]['key']
}) {
  return (
    <nav className="dashboard-nav" aria-label="Family features">
      <Link
        className={`dashboard-nav-link ${active === 'dashboard' ? 'dashboard-nav-link-active' : ''}`}
        aria-current={active === 'dashboard' ? 'page' : undefined}
        to={`/family/${familyId}`}
      >
        Overview
      </Link>
      {featureLinks.map((feature) => (
        <Link
          className={`dashboard-nav-link ${active === feature.key ? 'dashboard-nav-link-active' : ''}`}
          aria-current={active === feature.key ? 'page' : undefined}
          key={feature.key}
          to={`/family/${familyId}/${feature.key}`}
        >
          {feature.label}
        </Link>
      ))}
    </nav>
  )
}

export function FamilyDashboardPage({ familyId }: { familyId: string }) {
  const { auth, signOut } = useAuth()
  const navigate = useNavigate()
  const [state, setState] = useState<DashboardState>({ status: 'loading' })
  const [reload, setReload] = useState(0)

  useEffect(() => {
    if (!auth) return
    const token = auth.token
    const controller = new AbortController()

    async function loadDashboard() {
      try {
        const [family, members, purchases, notes, brands] = await Promise.all([
          getFamily(familyId, token, controller.signal),
          getFamilyMembers(familyId, token, controller.signal),
          getFamilyPurchases(familyId, token, controller.signal),
          getFamilyNotes(familyId, token, controller.signal),
          getBrands(token, controller.signal),
        ])
        const sizeGroups = await Promise.all(
          brands.map((brand) => getBrandSizes(brand.id, token, controller.signal)),
        )
        if (!controller.signal.aborted) {
          setState({
            status: 'loaded',
            data: { family, members, purchases, notes, brands, sizes: sizeGroups.flat() },
          })
        }
      } catch (cause) {
        if (controller.signal.aborted) return
        if (cause instanceof ApiError && cause.status === 401) {
          await signOut()
          navigate('/login', {
            replace: true,
            state: { notice: 'Your session expired. Please sign in again.' },
          })
          return
        }
        setState({
          status: 'error',
          message: getUserFacingError(cause, 'Could not load your dashboard. Please try again.'),
        })
      }
    }

    void loadDashboard()
    return () => controller.abort()
  }, [auth, familyId, navigate, reload, signOut])

  return (
    <main className="page family-page family-dashboard">
      <Link className="back-link" to="/family">
        <span aria-hidden="true">←</span> Back to your families
      </Link>
      {state.status === 'loading' && (
        <section className="status-card" aria-live="polite">
          <span className="loading-dot" />
          <p className="body-copy">Loading your family dashboard…</p>
        </section>
      )}
      {state.status === 'error' && (
        <section className="status-card error-card" aria-live="polite">
          <span className="status-icon coral-icon" aria-hidden="true">!</span>
          <div className="status-copy">
            <h1 className="card-title">We couldn’t load your dashboard.</h1>
            <p className="body-copy">{state.message}</p>
            <button
              className="auth-secondary"
              type="button"
              onClick={() => {
                setState({ status: 'loading' })
                setReload((current) => current + 1)
              }}
            >
              Try again
            </button>
          </div>
        </section>
      )}
      {state.status === 'loaded' && (
        <>
          <div className="family-heading">
            <div>
              <span className="eyebrow eyebrow-teal">YOUR HOME BASE</span>
              <h1 className="section-title family-title">{state.data.family.name}</h1>
              <p className="section-description">
                Your people, sizes, favorite brands, and recent purchases in one place.
              </p>
            </div>
            <div className="family-heading-icon" aria-hidden="true">⌂</div>
          </div>
          <FamilyFeatureNav familyId={familyId} active="dashboard" />
          <section className="dashboard-grid" aria-label="Family dashboard features">
            <DashboardTile
              href={`/family/${familyId}/members`}
              label="Family members"
              count={state.data.members.length}
              detail="People in your family space"
            />
            <DashboardTile
              href={`/family/${familyId}/sizes`}
              label="Saved sizes"
              count={state.data.sizes.length}
              detail="Sizes across your saved brands"
            />
            <DashboardTile
              href={`/family/${familyId}/brands`}
              label="Brands"
              count={state.data.brands.length}
              detail="Brands in your catalog"
            />
            <DashboardTile
              href={`/family/${familyId}/purchases`}
              label="Recent purchases"
              count={state.data.purchases.length}
              detail="Purchases for this family"
            />
          </section>
          <DashboardMembers data={state.data} familyId={familyId} />
          <DashboardSizes data={state.data} familyId={familyId} />
          <DashboardBrands data={state.data} familyId={familyId} />
          <DashboardPurchases data={state.data} familyId={familyId} />
        </>
      )}
    </main>
  )
}

function DashboardTile({
  href,
  label,
  count,
  detail,
}: {
  href: string
  label: string
  count: number
  detail: string
}) {
  return (
    <Link className="dashboard-tile" to={href}>
      <span className="dashboard-tile-label">{label}</span>
      <span className="dashboard-tile-count">{count}</span>
      <span className="dashboard-tile-detail">{detail}</span>
      <span className="dashboard-tile-action">Open <span aria-hidden="true">→</span></span>
    </Link>
  )
}

function DashboardMembers({ data, familyId }: { data: DashboardData; familyId: string }) {
  return (
    <section className="dashboard-panel">
      <div className="dashboard-panel-heading">
        <div>
          <span className="section-kicker">YOUR PEOPLE</span>
          <h2 className="card-title">Family members</h2>
        </div>
        <Link className="dashboard-view-link" to={`/family/${familyId}/members`}>View all</Link>
      </div>
      {data.members.length === 0 ? (
        <p className="body-copy">There aren’t any members here yet.</p>
      ) : (
        <div className="dashboard-record-list">
          {data.members.slice(0, 4).map((member) => (
            <div className="dashboard-record" key={member.id}>
              <span className="dashboard-record-name">{member.name}</span>
              <span className="dashboard-record-detail">{member.relationship}</span>
            </div>
          ))}
        </div>
      )}
    </section>
  )
}

function DashboardSizes({ data, familyId }: { data: DashboardData; familyId: string }) {
  const brandsById = new Map(data.brands.map((brand) => [brand.id, brand.name]))
  return (
    <section className="dashboard-panel">
      <div className="dashboard-panel-heading">
        <div>
          <span className="section-kicker">SIZE COLLECTION</span>
          <h2 className="card-title">Saved sizes</h2>
        </div>
        <Link className="dashboard-view-link" to={`/family/${familyId}/sizes`}>View all</Link>
      </div>
      {data.sizes.length === 0 ? (
        <p className="body-copy">There aren’t any sizes in the catalog yet.</p>
      ) : (
        <div className="dashboard-size-list">
          {data.sizes.slice(0, 12).map((size) => (
            <span className="dashboard-size-chip" key={size.id}>
              {brandsById.get(size.brandId) ?? 'Brand'} · {size.label}
            </span>
          ))}
        </div>
      )}
    </section>
  )
}

function DashboardBrands({ data, familyId }: { data: DashboardData; familyId: string }) {
  return (
    <section className="dashboard-panel">
      <div className="dashboard-panel-heading">
        <div>
          <span className="section-kicker">YOUR LABELS</span>
          <h2 className="card-title">Brands</h2>
        </div>
        <Link className="dashboard-view-link" to={`/family/${familyId}/brands`}>View all</Link>
      </div>
      {data.brands.length === 0 ? (
        <p className="body-copy">There aren’t any brands in the catalog yet.</p>
      ) : (
        <div className="dashboard-size-list">
          {data.brands.slice(0, 8).map((brand) => (
            <span className="dashboard-size-chip" key={brand.id}>{brand.name}</span>
          ))}
        </div>
      )}
    </section>
  )
}

function DashboardPurchases({ data, familyId }: { data: DashboardData; familyId: string }) {
  const membersById = new Map(data.members.map((member) => [member.id, member.name]))
  const sizesById = new Map(data.sizes.map((size) => [size.id, size]))
  const brandsById = new Map(data.brands.map((brand) => [brand.id, brand.name]))
  return (
    <section className="dashboard-panel">
      <div className="dashboard-panel-heading">
        <div>
          <span className="section-kicker">RECENT ACTIVITY</span>
          <h2 className="card-title">Recent purchases</h2>
        </div>
        <Link className="dashboard-view-link" to={`/family/${familyId}/purchases`}>View all</Link>
      </div>
      {data.purchases.length === 0 ? (
        <p className="body-copy">There aren’t any purchases to show yet.</p>
      ) : (
        <div className="dashboard-record-list">
          {data.purchases.slice(0, 5).map((purchase) => {
            const size = sizesById.get(purchase.sizeId)
            const sizeText = size
              ? `${brandsById.get(size.brandId) ?? 'Brand'} · ${size.label}`
              : 'Size unavailable'
            const amount = purchase.price === null
              ? ''
              : `${purchase.currencyCode} ${purchase.price.toFixed(2)}`
            return (
              <div className="dashboard-record dashboard-purchase" key={purchase.id}>
                <div>
                  <span className="dashboard-record-name">{purchase.productName}</span>
                  <span className="dashboard-record-detail">
                    {membersById.get(purchase.familyMemberId) ?? 'Family member'} · {sizeText}
                  </span>
                </div>
                <span className="dashboard-record-detail">
                  {purchase.purchasedOn}{amount ? ` · ${amount}` : ''}
                </span>
              </div>
            )
          })}
        </div>
      )}
    </section>
  )
}

export function FamilyFeaturePage({
  familyId,
  feature,
}: {
  familyId: string
  feature: 'sizes' | 'brands' | 'purchases'
}) {
  const { auth, signOut } = useAuth()
  const navigate = useNavigate()
  const [state, setState] = useState<FeatureState>({ status: 'loading' })
  const [reload, setReload] = useState(0)

  useEffect(() => {
    if (!auth) return
    const token = auth.token
    const controller = new AbortController()

    async function loadFeature() {
      try {
        const family = await getFamily(familyId, token, controller.signal)
        const [members, purchases, notes, brands] = await Promise.all([
          feature === 'purchases'
            ? getFamilyMembers(familyId, token, controller.signal)
            : Promise.resolve([]),
          feature === 'purchases'
            ? getFamilyPurchases(familyId, token, controller.signal)
            : Promise.resolve([]),
          feature === 'purchases'
            ? getFamilyNotes(familyId, token, controller.signal)
            : Promise.resolve([]),
          feature === 'brands' || feature === 'sizes' || feature === 'purchases'
            ? getBrands(token, controller.signal)
            : Promise.resolve([]),
        ])
        const sizeGroups = feature === 'sizes' || feature === 'purchases'
          ? await Promise.all(
              brands.map((brand) => getBrandSizes(brand.id, token, controller.signal)),
            )
          : []
        if (!controller.signal.aborted) {
          setState({
            status: 'loaded',
            data: { family, members, purchases, notes, brands, sizes: sizeGroups.flat() },
          })
        }
      } catch (cause) {
        if (controller.signal.aborted) return
        if (cause instanceof ApiError && cause.status === 401) {
          await signOut()
          navigate('/login', {
            replace: true,
            state: { notice: 'Your session expired. Please sign in again.' },
          })
          return
        }
        setState({
          status: 'error',
          message: getUserFacingError(cause, 'Could not load this section. Please try again.'),
        })
      }
    }

    void loadFeature()
    return () => controller.abort()
  }, [auth, familyId, feature, navigate, reload, signOut])

  const title = feature === 'sizes'
    ? 'Saved sizes'
    : feature === 'brands'
      ? 'Brands'
      : 'Purchases'

  return (
    <main className="page family-page family-dashboard">
      <Link className="back-link" to={`/family/${familyId}`}>
        <span aria-hidden="true">←</span> Back to dashboard
      </Link>
      {state.status === 'loading' && (
        <section className="status-card" aria-live="polite">
          <span className="loading-dot" />
          <p className="body-copy">Loading {title.toLowerCase()}…</p>
        </section>
      )}
      {state.status === 'error' && (
        <section className="status-card error-card" aria-live="polite">
          <span className="status-icon coral-icon" aria-hidden="true">!</span>
          <div className="status-copy">
            <h1 className="card-title">We couldn’t load {title.toLowerCase()}.</h1>
            <p className="body-copy">{state.message}</p>
            <button
              className="auth-secondary"
              type="button"
              onClick={() => {
                setState({ status: 'loading' })
                setReload((current) => current + 1)
              }}
            >
              Try again
            </button>
          </div>
        </section>
      )}
      {state.status === 'loaded' && (
        <>
          <div className="family-heading">
            <div>
              <span className="eyebrow eyebrow-teal">{state.data.family.name}</span>
              <h1 className="section-title family-title">{title}</h1>
              <p className="section-description">
                {feature === 'brands'
                  ? 'Manage brands in the shared catalog.'
                  : `Browse saved ${title.toLowerCase()} from your Familygrid database.`}
              </p>
            </div>
          </div>
          <FamilyFeatureNav familyId={familyId} active={feature} />
          {feature === 'brands' && auth && (
            <BrandList
              brands={state.data.brands}
              token={auth.token}
              onBrandSaved={(brand) => {
                setState((current) => {
                  if (current.status !== 'loaded') return current
                  const brands = current.data.brands.some((item) => item.id === brand.id)
                    ? current.data.brands.map((item) => item.id === brand.id ? brand : item)
                    : [...current.data.brands, brand]
                  return {
                    ...current,
                    data: {
                      ...current.data,
                      brands: brands.sort((left, right) => left.name.localeCompare(right.name)),
                    },
                  }
                })
              }}
              onBrandDeleted={(brandId) => {
                setState((current) => current.status === 'loaded'
                  ? {
                      ...current,
                      data: {
                        ...current.data,
                        brands: current.data.brands.filter((brand) => brand.id !== brandId),
                      },
                    }
                  : current)
              }}
              onUnauthorized={async () => {
                await signOut()
                navigate('/login', {
                  replace: true,
                  state: { notice: 'Your session expired. Please sign in again.' },
                })
              }}
            />
          )}
          {feature === 'sizes' && auth && (
            <SizeList
              familyId={familyId}
              brands={state.data.brands}
              sizes={state.data.sizes}
              token={auth.token}
              onSizeSaved={(size) => {
                setState((current) => current.status === 'loaded'
                  ? {
                      ...current,
                      data: {
                        ...current.data,
                        sizes: current.data.sizes.some((item) => item.id === size.id)
                          ? current.data.sizes.map((item) => item.id === size.id ? size : item)
                          : [...current.data.sizes, size],
                      },
                    }
                  : current)
              }}
              onSizeDeleted={(sizeId) => {
                setState((current) => current.status === 'loaded'
                  ? {
                      ...current,
                      data: {
                        ...current.data,
                        sizes: current.data.sizes.filter((size) => size.id !== sizeId),
                      },
                    }
                  : current)
              }}
              onUnauthorized={async () => {
                await signOut()
                navigate('/login', {
                  replace: true,
                  state: { notice: 'Your session expired. Please sign in again.' },
                })
              }}
            />
          )}
          {feature === 'purchases' && auth && (
            <PurchaseList
              familyId={familyId}
              token={auth.token}
              brands={state.data.brands}
              members={state.data.members}
              purchases={state.data.purchases}
              notes={state.data.notes}
              sizes={state.data.sizes}
              onPurchaseSaved={(purchase) => {
                setState((current) => current.status === 'loaded'
                  ? {
                      ...current,
                      data: {
                        ...current.data,
                        purchases: current.data.purchases.some((item) => item.id === purchase.id)
                          ? current.data.purchases.map((item) => item.id === purchase.id ? purchase : item)
                          : [purchase, ...current.data.purchases],
                      },
                    }
                  : current)
              }}
              onPurchaseDeleted={(purchaseId) => {
                setState((current) => current.status === 'loaded'
                  ? {
                      ...current,
                      data: {
                        ...current.data,
                        purchases: current.data.purchases.filter((item) => item.id !== purchaseId),
                        notes: current.data.notes.filter((item) => item.purchaseId !== purchaseId),
                      },
                    }
                  : current)
              }}
              onNoteSaved={(note) => {
                setState((current) => current.status === 'loaded'
                  ? {
                      ...current,
                      data: {
                        ...current.data,
                        notes: current.data.notes.some((item) => item.id === note.id)
                          ? current.data.notes.map((item) => item.id === note.id ? note : item)
                          : [note, ...current.data.notes],
                      },
                    }
                  : current)
              }}
              onNoteDeleted={(noteId) => {
                setState((current) => current.status === 'loaded'
                  ? {
                      ...current,
                      data: {
                        ...current.data,
                        notes: current.data.notes.filter((item) => item.id !== noteId),
                      },
                    }
                  : current)
              }}
              onUnauthorized={async () => {
                await signOut()
                navigate('/login', {
                  replace: true,
                  state: { notice: 'Your session expired. Please sign in again.' },
                })
              }}
            />
          )}
        </>
      )}
    </main>
  )
}

function BrandList({
  brands,
  token,
  onBrandSaved,
  onBrandDeleted,
  onUnauthorized,
}: {
  brands: Brand[]
  token: string
  onBrandSaved: (brand: Brand) => void
  onBrandDeleted: (brandId: number) => void
  onUnauthorized: () => Promise<void>
}) {
  const [query, setQuery] = useState('')
  const [formOpen, setFormOpen] = useState(false)
  const [editingId, setEditingId] = useState<number | null>(null)
  const [name, setName] = useState('')
  const [saving, setSaving] = useState(false)
  const [deletingId, setDeletingId] = useState<number | null>(null)
  const [error, setError] = useState('')
  const [notice, setNotice] = useState('')
  const busy = saving || deletingId !== null
  const normalizedQuery = query.trim().toLocaleLowerCase()
  const filteredBrands = brands.filter((brand) =>
    `${brand.name} ${brand.websiteUrl ?? ''}`.toLocaleLowerCase().includes(normalizedQuery),
  )

  function startAdding() {
    const shouldOpen = !(formOpen && editingId === null)
    setError('')
    setNotice('')
    setEditingId(null)
    setName('')
    setFormOpen(shouldOpen)
  }

  function startEditing(brand: Brand) {
    setError('')
    setNotice('')
    setEditingId(brand.id)
    setName(brand.name)
    setFormOpen(true)
  }

  function cancelForm() {
    setFormOpen(false)
    setEditingId(null)
    setName('')
    setError('')
  }

  async function saveBrand(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    const normalizedName = name.trim()
    if (!normalizedName) {
      setError('Enter a brand name.')
      return
    }
    if (normalizedName.length > 120) {
      setError('Brand names must be 120 characters or fewer.')
      return
    }
    const duplicate = brands.some((brand) =>
      brand.id !== editingId &&
      brand.name.toLocaleLowerCase() === normalizedName.toLocaleLowerCase(),
    )
    if (duplicate) {
      setError('A brand with this name already exists.')
      return
    }

    setSaving(true)
    setError('')
    setNotice('')
    try {
      const brand = editingId === null
        ? await createBrand(token, normalizedName)
        : await updateBrand(token, editingId, normalizedName)
      onBrandSaved(brand)
      setFormOpen(false)
      setEditingId(null)
      setName('')
      setNotice(`${brand.name} ${editingId === null ? 'added' : 'updated'}.`)
    } catch (cause) {
      if (cause instanceof ApiError && cause.status === 401) {
        await onUnauthorized()
        return
      }
      setError(getUserFacingError(cause, 'Could not save this brand. Please try again.'))
    } finally {
      setSaving(false)
    }
  }

  async function removeBrand(brand: Brand) {
    if (
      busy ||
      !window.confirm(
        `Permanently delete ${brand.name} from the shared catalog? Its catalog sizes and all families’ saved sizes will also be removed. Deletion is blocked if any of its sizes are used in purchase history.`,
      )
    ) {
      return
    }
    setDeletingId(brand.id)
    setError('')
    setNotice('')
    try {
      await deleteBrand(token, brand.id)
      onBrandDeleted(brand.id)
      if (editingId === brand.id) cancelForm()
      setNotice(`${brand.name} deleted.`)
    } catch (cause) {
      if (cause instanceof ApiError && cause.status === 401) {
        await onUnauthorized()
        return
      }
      setError(getUserFacingError(cause, 'Could not delete this brand. Please try again.'))
    } finally {
      setDeletingId(null)
    }
  }

  return (
    <section className="dashboard-panel brands-panel">
      <div className="dashboard-panel-heading">
        <div>
          <h2 className="card-title">Manage Brands ({brands.length})</h2>
          <p className="body-copy">Add, edit, find, and remove brands in the shared catalog.</p>
        </div>
        <button
          className="auth-submit brand-add-button"
          type="button"
          disabled={busy}
          onClick={startAdding}
        >
          {formOpen && editingId === null ? 'Cancel' : 'Add brand'}
        </button>
      </div>
      {error && <p className="auth-notice auth-notice-error" role="alert">{error}</p>}
      {notice && <p className="auth-notice" role="status">{notice}</p>}
      <label className="auth-field brand-search">
        <span>Search brands</span>
        <input
          type="search"
          value={query}
          onChange={(event) => setQuery(event.target.value)}
          placeholder="Search by brand or website"
          autoComplete="off"
        />
      </label>
      {formOpen && (
        <form className="auth-form brand-form" onSubmit={(event) => void saveBrand(event)}>
          <h3 className="card-title">{editingId === null ? 'Add a brand' : 'Edit brand'}</h3>
          <label className="auth-field">
            <span>Brand name</span>
            <input
              type="text"
              value={name}
              onChange={(event) => setName(event.target.value)}
              maxLength={120}
              autoComplete="off"
              required
              autoFocus
            />
          </label>
          <div className="brand-form-actions">
            <button className="auth-submit" type="submit" disabled={busy}>
              {saving ? 'Saving…' : editingId === null ? 'Save brand' : 'Save changes'}
            </button>
            <button className="auth-secondary" type="button" disabled={busy} onClick={cancelForm}>
              Cancel
            </button>
          </div>
        </form>
      )}
      {brands.length === 0 ? (
        <p className="body-copy">There aren’t any brands in the catalog yet. Add one to get started.</p>
      ) : filteredBrands.length === 0 ? (
        <p className="body-copy">No brands match “{query.trim()}”.</p>
      ) : (
        <div className="dashboard-record-list">
          {filteredBrands.map((brand) => (
            <div className="dashboard-record brand-record" key={brand.id}>
              <div className="brand-record-info">
                <span className="dashboard-record-name">{brand.name}</span>
                {brand.websiteUrl && (
                  <a className="dashboard-view-link" href={brand.websiteUrl} target="_blank" rel="noreferrer">
                    {brand.websiteUrl}
                  </a>
                )}
              </div>
              <div className="brand-record-actions">
                <button
                  className="brand-action-button"
                  type="button"
                  disabled={busy}
                  aria-label={`Edit ${brand.name}`}
                  onClick={() => startEditing(brand)}
                >
                  Edit
                </button>
                <button
                  className="brand-action-button brand-delete-button"
                  type="button"
                  disabled={busy}
                  aria-label={`Delete ${brand.name}`}
                  onClick={() => void removeBrand(brand)}
                >
                  {deletingId === brand.id ? 'Deleting…' : 'Delete'}
                </button>
              </div>
            </div>
          ))}
        </div>
      )}
    </section>
  )
}

function SizeList({
  familyId,
  brands,
  sizes,
  token,
  onSizeSaved,
  onSizeDeleted,
  onUnauthorized,
}: {
  familyId: string
  brands: Brand[]
  sizes: Size[]
  token: string
  onSizeSaved: (size: Size) => void
  onSizeDeleted: (sizeId: number) => void
  onUnauthorized: () => Promise<void>
}) {
  const [formOpen, setFormOpen] = useState(false)
  const [editingId, setEditingId] = useState<number | null>(null)
  const [brandId, setBrandId] = useState('')
  const [category, setCategory] = useState('clothing')
  const [sizeSystem, setSizeSystem] = useState('standard')
  const [label, setLabel] = useState('')
  const [saving, setSaving] = useState(false)
  const [deletingId, setDeletingId] = useState<number | null>(null)
  const [error, setError] = useState('')
  const [notice, setNotice] = useState('')
  const brandsById = new Map(brands.map((brand) => [brand.id, brand.name]))

  function startAdding() {
    setEditingId(null)
    setBrandId(brands[0] ? String(brands[0].id) : '')
    setCategory('clothing')
    setSizeSystem('standard')
    setLabel('')
    setError('')
    setNotice('')
    setFormOpen(true)
  }

  function startEditing(size: Size) {
    setEditingId(size.id)
    setBrandId(String(size.brandId))
    setCategory(size.category)
    setSizeSystem(size.sizeSystem)
    setLabel(size.label)
    setError('')
    setNotice('')
    setFormOpen(true)
  }

  async function saveSize(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    const parsedBrandId = Number(brandId)
    const draft: SizeInput = {
      category: category.trim(),
      sizeSystem: sizeSystem.trim(),
      label: label.trim(),
    }
    if (
      !Number.isSafeInteger(parsedBrandId) ||
      parsedBrandId <= 0 ||
      !brands.some((brand) => brand.id === parsedBrandId) ||
      !draft.category ||
      !draft.sizeSystem ||
      !draft.label
    ) {
      setError('Choose a brand and enter a category, size system, and size label.')
      return
    }
    setSaving(true)
    setError('')
    setNotice('')
    try {
      const size = editingId === null
        ? await createBrandSize(parsedBrandId, token, draft)
        : await updateBrandSize(editingId, token, draft)
      onSizeSaved(size)
      setFormOpen(false)
      setEditingId(null)
      setNotice(`Size ${editingId === null ? 'added' : 'updated'}.`)
    } catch (cause) {
      if (cause instanceof ApiError && cause.status === 401) {
        await onUnauthorized()
        return
      }
      setError(getUserFacingError(cause, 'Could not save this size. Please try again.'))
    } finally {
      setSaving(false)
    }
  }

  async function removeSize(size: Size) {
    if (
      saving ||
      deletingId !== null ||
      !window.confirm(`Permanently delete the ${size.label} size from ${brandsById.get(size.brandId) ?? 'this brand'}?`)
    ) {
      return
    }
    setDeletingId(size.id)
    setError('')
    setNotice('')
    try {
      await deleteBrandSize(size.id, token)
      onSizeDeleted(size.id)
      if (editingId === size.id) {
        setEditingId(null)
        setFormOpen(false)
      }
      setNotice(`${size.label} deleted.`)
    } catch (cause) {
      if (cause instanceof ApiError && cause.status === 401) {
        await onUnauthorized()
        return
      }
      setError(getUserFacingError(cause, 'Could not delete this size. Please try again.'))
    } finally {
      setDeletingId(null)
    }
  }

  const busy = saving || deletingId !== null

  return (
    <section className="dashboard-panel">
      <div className="dashboard-panel-heading">
        <h2 className="card-title">Saved sizes ({sizes.length})</h2>
        <button
          className="auth-submit brand-add-button"
          type="button"
          disabled={busy || brands.length === 0}
          onClick={() => formOpen ? setFormOpen(false) : startAdding()}
        >
          {formOpen && editingId === null ? 'Cancel' : 'Add size'}
        </button>
      </div>
      {error && <p className="auth-notice auth-notice-error" role="alert">{error}</p>}
      {notice && <p className="auth-notice" role="status">{notice}</p>}
      {brands.length === 0 && (
        <p className="body-copy">
          Add a brand before saving a size. <Link to={`/family/${familyId}/brands`}>Manage brands</Link>
        </p>
      )}
      {formOpen && (
        <form className="auth-form brand-form" onSubmit={(event) => void saveSize(event)}>
          <h3 className="card-title">{editingId === null ? 'Add a size' : 'Edit size'}</h3>
          <label className="auth-field">
            <span>Brand</span>
            <select
              value={brandId}
              onChange={(event) => setBrandId(event.target.value)}
              disabled={editingId !== null}
              required
            >
              {brands.map((brand) => <option key={brand.id} value={brand.id}>{brand.name}</option>)}
            </select>
          </label>
          <label className="auth-field">
            <span>Category</span>
            <input value={category} onChange={(event) => setCategory(event.target.value)} maxLength={80} required />
          </label>
          <label className="auth-field">
            <span>Size system</span>
            <input value={sizeSystem} onChange={(event) => setSizeSystem(event.target.value)} maxLength={80} required />
          </label>
          <label className="auth-field">
            <span>Size label</span>
            <input value={label} onChange={(event) => setLabel(event.target.value)} maxLength={80} required />
          </label>
          <div className="brand-form-actions">
            <button className="auth-submit" type="submit" disabled={busy}>
              {saving ? 'Saving…' : editingId === null ? 'Save size' : 'Save changes'}
            </button>
            <button className="auth-secondary" type="button" disabled={busy} onClick={() => setFormOpen(false)}>
              Cancel
            </button>
          </div>
        </form>
      )}
      {sizes.length === 0 ? (
        <p className="body-copy">There aren’t any sizes in the catalog yet. Add one to get started.</p>
      ) : (
        <div className="dashboard-record-list">
          {sizes.map((size) => (
            <div className="dashboard-record" key={size.id}>
              <div>
                <span className="dashboard-record-name">{size.label}</span>
                <span className="dashboard-record-detail">
                  {brandsById.get(size.brandId) ?? 'Brand'} · {size.category} · {size.sizeSystem}
                </span>
              </div>
              <div className="brand-record-actions">
                <button className="brand-action-button" type="button" disabled={busy} onClick={() => startEditing(size)}>
                  Edit
                </button>
                <button
                  className="brand-action-button brand-delete-button"
                  type="button"
                  disabled={busy}
                  onClick={() => void removeSize(size)}
                >
                  {deletingId === size.id ? 'Deleting…' : 'Delete'}
                </button>
              </div>
            </div>
          ))}
        </div>
      )}
    </section>
  )
}

function PurchaseList({
  familyId,
  token,
  brands,
  members,
  purchases,
  notes,
  sizes,
  onPurchaseSaved,
  onPurchaseDeleted,
  onNoteSaved,
  onNoteDeleted,
  onUnauthorized,
}: {
  familyId: string
  token: string
  brands: Brand[]
  members: FamilyMember[]
  purchases: Purchase[]
  notes: Note[]
  sizes: Size[]
  onPurchaseSaved: (purchase: Purchase) => void
  onPurchaseDeleted: (purchaseId: number) => void
  onNoteSaved: (note: Note) => void
  onNoteDeleted: (noteId: number) => void
  onUnauthorized: () => Promise<void>
}) {
  const [formOpen, setFormOpen] = useState(false)
  const [editingId, setEditingId] = useState<number | null>(null)
  const [viewingId, setViewingId] = useState<number | null>(null)
  const [memberId, setMemberId] = useState('')
  const [brandId, setBrandId] = useState('')
  const [sizeId, setSizeId] = useState('')
  const [productName, setProductName] = useState('')
  const [purchasedOn, setPurchasedOn] = useState(todayAsDateInput)
  const [price, setPrice] = useState('')
  const [currencyCode, setCurrencyCode] = useState('USD')
  const [noteBody, setNoteBody] = useState('')
  const [saving, setSaving] = useState(false)
  const [deletingId, setDeletingId] = useState<number | null>(null)
  const [error, setError] = useState('')
  const [notice, setNotice] = useState('')
  const [savedNote, setSavedNote] = useState<Note | null>(null)
  const membersById = new Map(members.map((member) => [member.id, member.name]))
  const sizesById = new Map(sizes.map((size) => [size.id, size]))
  const brandsById = new Map(brands.map((brand) => [brand.id, brand.name]))
  const notesByPurchase = new Map<number, Note[]>()
  for (const note of notes) {
    if (note.purchaseId !== null) {
      notesByPurchase.set(note.purchaseId, [...(notesByPurchase.get(note.purchaseId) ?? []), note])
    }
  }
  const availableSizes = sizes.filter((size) => String(size.brandId) === brandId)
  const brandsWithSizes = brands.filter((brand) =>
    sizes.some((size) => size.brandId === brand.id),
  )
  const busy = saving || deletingId !== null

  function resetForm() {
    setFormOpen(false)
    setEditingId(null)
    setMemberId('')
    setBrandId('')
    setSizeId('')
    setProductName('')
    setPurchasedOn(todayAsDateInput())
    setPrice('')
    setCurrencyCode('USD')
    setNoteBody('')
    setSavedNote(null)
    setError('')
  }

  function startAdding() {
    resetForm()
    setFormOpen(true)
    setMemberId(members[0] ? String(members[0].id) : '')
    const firstSize = sizes[0]
    setBrandId(firstSize ? String(firstSize.brandId) : '')
    setSizeId(firstSize ? String(firstSize.id) : '')
  }

  function startEditing(purchase: Purchase) {
    const savedNotes = notesByPurchase.get(purchase.id) ?? []
    const size = sizesById.get(purchase.sizeId)
    setError('')
    setNotice('')
    setViewingId(null)
    setEditingId(purchase.id)
    setMemberId(String(purchase.familyMemberId))
    setBrandId(size ? String(size.brandId) : '')
    setSizeId(String(purchase.sizeId))
    setProductName(purchase.productName)
    setPurchasedOn(purchase.purchasedOn)
    setPrice(purchase.price === null ? '' : String(purchase.price))
    setCurrencyCode(purchase.currencyCode)
    setSavedNote(savedNotes[0] ?? null)
    setNoteBody(savedNotes[0]?.body ?? '')
    setFormOpen(true)
  }

  async function savePurchase(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    if (!token) return
    const parsedMemberId = Number(memberId)
    const parsedBrandId = Number(brandId)
    const parsedSizeId = Number(sizeId)
    const parsedPrice = Number(price)
    const normalizedName = productName.trim()
    const normalizedCurrency = currencyCode.trim().toUpperCase()
    if (
      !Number.isSafeInteger(parsedMemberId) || parsedMemberId <= 0 ||
      !Number.isSafeInteger(parsedBrandId) || parsedBrandId <= 0 ||
      !Number.isSafeInteger(parsedSizeId) || parsedSizeId <= 0 ||
      sizesById.get(parsedSizeId)?.brandId !== parsedBrandId ||
      !normalizedName || normalizedName.length > 200 ||
      !Number.isFinite(parsedPrice) || parsedPrice < 0 || parsedPrice >= 10_000_000_000 ||
      !/^[A-Z]{3}$/.test(normalizedCurrency) ||
      !purchasedOn
    ) {
      setError('Enter a product, family member, brand, size, valid price, currency, and date.')
      return
    }
    const input: PurchaseInput = {
      familyMemberId: parsedMemberId,
      sizeId: parsedSizeId,
      productName: normalizedName,
      purchasedOn,
      price: parsedPrice,
      currencyCode: normalizedCurrency,
    }

    setSaving(true)
    setError('')
    setNotice('')
    try {
      const purchase = editingId === null
        ? await createFamilyPurchase(familyId, token, input)
        : await updateFamilyPurchase(familyId, editingId, token, input)
      onPurchaseSaved(purchase)
      setEditingId(purchase.id)
      setViewingId(null)
      const body = noteBody.trim()
      try {
        if (body && savedNote) {
          const updated = await updateFamilyNote(familyId, savedNote.id, token, body)
          onNoteSaved(updated)
          setSavedNote(updated)
        } else if (body) {
          const created = await createFamilyNote(familyId, token, purchase.id, body)
          onNoteSaved(created)
          setSavedNote(created)
        } else if (savedNote) {
          await deleteFamilyNote(familyId, savedNote.id, token)
          onNoteDeleted(savedNote.id)
          setSavedNote(null)
        }
      } catch (cause) {
        if (cause instanceof ApiError && cause.status === 401) {
          await onUnauthorized()
          return
        }
        setError(
          `Purchase saved, but its note could not be saved: ${
            getUserFacingError(cause)
          }`,
        )
        return
      }
      setNotice(`Purchase ${editingId === null ? 'added' : 'updated'}.`)
      setFormOpen(false)
      setEditingId(null)
      setMemberId('')
      setBrandId('')
      setSizeId('')
      setProductName('')
      setPrice('')
      setNoteBody('')
      setSavedNote(null)
    } catch (cause) {
      if (cause instanceof ApiError && cause.status === 401) {
        await onUnauthorized()
        return
      }
      setError(getUserFacingError(cause, 'Could not save this purchase. Please try again.'))
    } finally {
      setSaving(false)
    }
  }

  async function removePurchase(purchase: Purchase) {
    if (
      busy ||
      !window.confirm(`Permanently delete the purchase of ${purchase.productName}? Its attached notes will also be deleted.`)
    ) {
      return
    }
    setDeletingId(purchase.id)
    setError('')
    setNotice('')
    try {
      await deleteFamilyPurchase(familyId, purchase.id, token)
      onPurchaseDeleted(purchase.id)
      if (viewingId === purchase.id) setViewingId(null)
      if (editingId === purchase.id) resetForm()
      setNotice('Purchase deleted.')
    } catch (cause) {
      if (cause instanceof ApiError && cause.status === 401) {
        await onUnauthorized()
        return
      }
      setError(getUserFacingError(cause, 'Could not delete this purchase. Please try again.'))
    } finally {
      setDeletingId(null)
    }
  }

  return (
    <section className="dashboard-panel purchase-panel">
      <div className="dashboard-panel-heading">
        <h2 className="card-title">Purchase History ({purchases.length})</h2>
        <button className="auth-submit purchase-add-button" type="button" disabled={busy || members.length === 0 || sizes.length === 0} onClick={startAdding}>
          Add purchase
        </button>
      </div>
      {members.length === 0 && <p className="body-copy">Add a family member before recording a purchase.</p>}
      {sizes.length === 0 && <p className="body-copy">Add a brand size before recording a purchase.</p>}
      {error && <p className="auth-notice auth-notice-error" role="alert">{error}</p>}
      {notice && <p className="auth-notice" role="status">{notice}</p>}
      {formOpen && (
        <form className="auth-form purchase-form" onSubmit={(event) => void savePurchase(event)}>
          <h3 className="card-title">{editingId === null ? 'Add purchase' : 'Edit purchase'}</h3>
          <div className="purchase-form-grid">
            <label className="auth-field">
              <span>Product</span>
              <input value={productName} onChange={(event) => setProductName(event.target.value)} maxLength={200} required />
            </label>
            <label className="auth-field">
              <span>Family member</span>
              <select value={memberId} onChange={(event) => setMemberId(event.target.value)} required>
                <option value="">Choose a member</option>
                {members.map((member) => <option key={member.id} value={member.id}>{member.name}</option>)}
              </select>
            </label>
            <label className="auth-field">
              <span>Brand</span>
              <select
                value={brandId}
                onChange={(event) => {
                  setBrandId(event.target.value)
                  const firstSize = sizes.find((size) => String(size.brandId) === event.target.value)
                  setSizeId(firstSize ? String(firstSize.id) : '')
                }}
                required
              >
                <option value="">Choose a brand</option>
                {brandsWithSizes.map((brand) => <option key={brand.id} value={brand.id}>{brand.name}</option>)}
              </select>
            </label>
            <label className="auth-field">
              <span>Size</span>
              <select value={sizeId} onChange={(event) => setSizeId(event.target.value)} required>
                <option value="">Choose a size</option>
                {availableSizes.map((size) => (
                  <option key={size.id} value={size.id}>
                    {size.label} · {size.category} · {size.sizeSystem}
                  </option>
                ))}
              </select>
            </label>
            <label className="auth-field">
              <span>Price</span>
              <input type="number" min="0" step="0.01" value={price} onChange={(event) => setPrice(event.target.value)} required />
            </label>
            <label className="auth-field">
              <span>Currency code</span>
              <input value={currencyCode} onChange={(event) => setCurrencyCode(event.target.value)} maxLength={3} pattern="[A-Za-z]{3}" required />
            </label>
            <label className="auth-field">
              <span>Date purchased</span>
              <input type="date" value={purchasedOn} onChange={(event) => setPurchasedOn(event.target.value)} required />
            </label>
          </div>
          <label className="auth-field purchase-note-field">
            <span>Notes</span>
            <textarea value={noteBody} onChange={(event) => setNoteBody(event.target.value)} maxLength={10000} rows={3} />
          </label>
          {(notesByPurchase.get(editingId ?? -1)?.length ?? 0) > 1 && (
            <p className="body-copy">Additional existing notes are preserved; this field edits the first note.</p>
          )}
          <div className="purchase-form-actions">
            <button className="auth-submit" type="submit" disabled={busy}>{saving ? 'Saving…' : 'Save purchase'}</button>
            <button className="auth-secondary" type="button" disabled={busy} onClick={resetForm}>Cancel</button>
          </div>
        </form>
      )}
      {purchases.length === 0 ? (
        <p className="body-copy">There aren’t any purchases to show yet. Add one to start your history.</p>
      ) : (
        <div className="dashboard-record-list">
          {purchases.map((purchase) => {
            const size = sizesById.get(purchase.sizeId)
            const sizeText = size
              ? `${brandsById.get(size.brandId) ?? 'Brand'} · ${size.label}`
              : 'Size unavailable'
            const amount = purchase.price === null
              ? ''
              : `${purchase.currencyCode} ${purchase.price.toFixed(2)}`
            const purchaseNotes = notesByPurchase.get(purchase.id) ?? []
            return (
              <div className="purchase-card" key={purchase.id}>
                <div className="dashboard-record dashboard-purchase">
                  <div>
                    <span className="dashboard-record-name">{purchase.productName}</span>
                    <span className="dashboard-record-detail">
                      {membersById.get(purchase.familyMemberId) ?? 'Family member'} · {sizeText}
                    </span>
                  </div>
                  <span className="dashboard-record-detail">
                    {purchase.purchasedOn}{amount ? ` · ${amount}` : ''}
                  </span>
                </div>
                <div className="purchase-actions">
                  <button className="brand-action-button" type="button" disabled={busy} onClick={() => setViewingId(viewingId === purchase.id ? null : purchase.id)}>
                    {viewingId === purchase.id ? 'Hide' : 'View'}
                  </button>
                  <button className="brand-action-button" type="button" disabled={busy} onClick={() => startEditing(purchase)}>Edit</button>
                  <button className="brand-action-button brand-delete-button" type="button" disabled={busy} onClick={() => void removePurchase(purchase)}>
                    {deletingId === purchase.id ? 'Deleting…' : 'Delete'}
                  </button>
                </div>
                {viewingId === purchase.id && (
                  <div className="purchase-detail">
                    <p><strong>Product:</strong> {purchase.productName}</p>
                    <p><strong>Brand and size:</strong> {sizeText}</p>
                    <p><strong>Purchased for:</strong> {membersById.get(purchase.familyMemberId) ?? 'Family member'}</p>
                    <p><strong>Date:</strong> {purchase.purchasedOn}</p>
                    <p><strong>Price:</strong> {amount || 'Not recorded'}</p>
                    <div className="purchase-notes">
                      <strong>Notes</strong>
                      {purchaseNotes.length === 0
                        ? <p>No notes for this purchase.</p>
                        : purchaseNotes.map((note) => <p key={note.id}>{note.body}</p>)}
                    </div>
                  </div>
                )}
              </div>
            )
          })}
        </div>
      )}
    </section>
  )
}
