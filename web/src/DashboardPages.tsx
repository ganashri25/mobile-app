import { useEffect, useState } from 'react'
import { Link, useNavigate } from 'react-router-dom'
import {
  ApiError,
  getBrandSizes,
  getBrands,
  getFamily,
  getFamilyMembers,
  getFamilyPurchases,
  type Brand,
  type Family,
  type FamilyMember,
  type Purchase,
  type Size,
} from './api'
import { useAuth } from './auth-context'

type DashboardData = {
  family: Family
  members: FamilyMember[]
  brands: Brand[]
  sizes: Size[]
  purchases: Purchase[]
}

type DashboardState =
  | { status: 'loading' }
  | { status: 'loaded'; data: DashboardData }
  | { status: 'error'; message: string }

type FeatureState =
  | { status: 'loading' }
  | { status: 'loaded'; data: DashboardData }
  | { status: 'error'; message: string }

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
        const [family, members, purchases, brands] = await Promise.all([
          getFamily(familyId, token, controller.signal),
          getFamilyMembers(familyId, token, controller.signal),
          getFamilyPurchases(familyId, token, controller.signal),
          getBrands(token, controller.signal),
        ])
        const sizeGroups = await Promise.all(
          brands.map((brand) => getBrandSizes(brand.id, token, controller.signal)),
        )
        if (!controller.signal.aborted) {
          setState({
            status: 'loaded',
            data: { family, members, purchases, brands, sizes: sizeGroups.flat() },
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
          message: cause instanceof Error ? cause.message : 'Could not load your dashboard.',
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
        const [members, purchases, brands] = await Promise.all([
          feature === 'purchases'
            ? getFamilyMembers(familyId, token, controller.signal)
            : Promise.resolve([]),
          feature === 'purchases'
            ? getFamilyPurchases(familyId, token, controller.signal)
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
            data: { family, members, purchases, brands, sizes: sizeGroups.flat() },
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
          message: cause instanceof Error ? cause.message : 'Could not load this section.',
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
              <p className="section-description">Browse saved {title.toLowerCase()} from your Familygrid database.</p>
            </div>
          </div>
          <FamilyFeatureNav familyId={familyId} active={feature} />
          {feature === 'brands' && <BrandList brands={state.data.brands} />}
          {feature === 'sizes' && (
            <SizeList brands={state.data.brands} sizes={state.data.sizes} />
          )}
          {feature === 'purchases' && (
            <PurchaseList
              brands={state.data.brands}
              members={state.data.members}
              purchases={state.data.purchases}
              sizes={state.data.sizes}
            />
          )}
        </>
      )}
    </main>
  )
}

function BrandList({ brands }: { brands: Brand[] }) {
  return (
    <section className="dashboard-panel">
      <h2 className="card-title">Brands ({brands.length})</h2>
      {brands.length === 0 ? (
        <p className="body-copy">There aren’t any brands in the catalog yet.</p>
      ) : (
        <div className="dashboard-record-list">
          {brands.map((brand) => (
            <div className="dashboard-record" key={brand.id}>
              <span className="dashboard-record-name">{brand.name}</span>
              {brand.websiteUrl && (
                <a className="dashboard-view-link" href={brand.websiteUrl} target="_blank" rel="noreferrer">
                  Visit website
                </a>
              )}
            </div>
          ))}
        </div>
      )}
    </section>
  )
}

function SizeList({ brands, sizes }: { brands: Brand[]; sizes: Size[] }) {
  const brandsById = new Map(brands.map((brand) => [brand.id, brand.name]))
  return (
    <section className="dashboard-panel">
      <h2 className="card-title">Saved sizes ({sizes.length})</h2>
      {sizes.length === 0 ? (
        <p className="body-copy">There aren’t any sizes in the catalog yet.</p>
      ) : (
        <div className="dashboard-record-list">
          {sizes.map((size) => (
            <div className="dashboard-record" key={size.id}>
              <span className="dashboard-record-name">{size.label}</span>
              <span className="dashboard-record-detail">
                {brandsById.get(size.brandId) ?? 'Brand'} · {size.category} · {size.sizeSystem}
              </span>
            </div>
          ))}
        </div>
      )}
    </section>
  )
}

function PurchaseList({
  brands,
  members,
  purchases,
  sizes,
}: {
  brands: Brand[]
  members: FamilyMember[]
  purchases: Purchase[]
  sizes: Size[]
}) {
  const membersById = new Map(members.map((member) => [member.id, member.name]))
  const sizesById = new Map(sizes.map((size) => [size.id, size]))
  const brandsById = new Map(brands.map((brand) => [brand.id, brand.name]))
  return (
    <section className="dashboard-panel">
      <h2 className="card-title">Purchases ({purchases.length})</h2>
      {purchases.length === 0 ? (
        <p className="body-copy">There aren’t any purchases to show yet.</p>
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
