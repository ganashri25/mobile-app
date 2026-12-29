export type FamilyMember = {
  id: number
  name: string
  relationship: string
  membershipRole: string
}

export type UserProfile = {
  id: number
  email: string
  displayName: string
  createdAt?: string
  updatedAt?: string
}

export type UserSettings = {
  notificationsEnabled: boolean
  emailNotifications: boolean
  measurementUnit: 'cm' | 'in'
  themeMode: 'light' | 'dark' | 'system'
  updatedAt?: string | null
}

export type UpdateUserSettingsInput = {
  notificationsEnabled?: boolean
  emailNotifications?: boolean
  measurementUnit?: 'cm' | 'in'
  themeMode?: 'light' | 'dark' | 'system'
}

export type Family = {
  id: number
  name: string
}

export type Brand = {
  id: number
  name: string
  websiteUrl: string | null
}

export type Size = {
  id: number
  brandId: number
  category: string
  sizeSystem: string
  label: string
  sortOrder: number
}

export type Purchase = {
  id: number
  familyMemberId: number
  sizeId: number
  productName: string
  purchasedOn: string
  price: number | null
  currencyCode: string
}

export type PurchaseInput = {
  familyMemberId: number
  sizeId: number
  productName: string
  purchasedOn: string
  price: number
  currencyCode: string
}

export type Note = {
  id: number
  familyId: number
  authorUserId: number | null
  familyMemberId: number | null
  purchaseId: number | null
  measurementId: number | null
  body: string
  createdAt: string
  updatedAt: string
}

export type Measurement = {
  id: number
  familyMemberId: number
  measurementType: string
  value: number
  unit: string
  measuredAt: string
  note: string | null
  createdAt: string
  updatedAt: string
}

export type MeasurementInput = {
  measurementType: string
  value: number
  unit: string
  measuredAt: string
}

export type MemberBrandSize = {
  id: number
  familyMemberId: number
  brandId: number
  brandName: string
  category: string
  sizeSystem: string
  label: string
  createdAt: string
  updatedAt: string
}

export type MemberBrandSizeInput = {
  brandId: number
  category: string
  sizeSystem: string
  label: string
}

export type CreateFamilyMember = {
  name: string
  relationship: string
}

export type AuthResponse = {
  accessToken: string
  tokenType: 'Bearer'
  expiresIn: number
  user: UserProfile
}

const apiBaseUrl = import.meta.env.VITE_API_BASE_URL ?? 'http://localhost:8080'

export class ApiError extends Error {
  readonly status: number
  readonly code?: string

  constructor(message: string, status: number, code?: string) {
    super(message)
    this.name = 'ApiError'
    this.status = status
    this.code = code
  }
}

export function getUserFacingError(
  cause: unknown,
  fallback = 'Something went wrong. Please try again.',
): string {
  if (!(cause instanceof ApiError)) return fallback
  if (cause.status === 0) return cause.message
  if (cause.code === 'invalid_credentials') return 'Email or password is incorrect.'
  if (cause.code === 'invalid_current_password') return 'Current password is incorrect.'
  if (cause.code === 'password_unchanged') {
    return 'Choose a new password different from your current password.'
  }
  if (cause.status === 400 || cause.status === 422) {
    return 'Please check your information and try again.'
  }
  if (cause.status === 401) {
    return 'Please sign in again to continue.'
  }
  if (cause.status === 403) return 'You don’t have permission to do that.'
  if (cause.status === 404) return 'That information is no longer available.'
  if (cause.status === 409) {
    return 'That information has changed or already exists. Please refresh and try again.'
  }
  if (cause.status === 429) {
    return 'Too many attempts. Please wait a moment and try again.'
  }
  if (cause.status >= 500) {
    return 'We’re having trouble right now. Please try again later.'
  }
  return fallback
}

async function request<T>(
  path: string,
  options: {
    method: 'GET' | 'POST' | 'PATCH' | 'DELETE'
    body?: unknown
    token?: string
    signal?: AbortSignal
  },
): Promise<T> {
  let response: Response
  try {
    response = await fetch(`${apiBaseUrl}${path}`, {
      method: options.method,
      signal: options.signal,
      headers: {
        ...(options.body === undefined ? {} : { 'Content-Type': 'application/json' }),
        ...(options.token ? { Authorization: `Bearer ${options.token}` } : {}),
      },
      ...(options.body === undefined ? {} : { body: JSON.stringify(options.body) }),
    })
  } catch (cause) {
    if (cause instanceof DOMException && cause.name === 'AbortError') throw cause
    throw new ApiError('Could not reach Familygrid. Check your connection and try again.', 0)
  }

  const text = response.status === 204 ? '' : await response.text()
  let payload: unknown
  if (text) {
    try {
      payload = JSON.parse(text) as unknown
    } catch {
      payload = undefined
    }
  }

  if (!response.ok) {
    const code =
      typeof payload === 'object' &&
      payload !== null &&
      'code' in payload &&
      typeof payload.code === 'string'
        ? payload.code
        : undefined
    const message = getUserFacingError(
      new ApiError('', response.status, code),
      'We couldn’t complete that request. Please try again.',
    )
    throw new ApiError(message, response.status, code)
  }
  if (response.status === 204) return undefined as T
  if (payload === undefined) throw new Error('Familygrid returned an invalid response.')
  return payload as T
}

export function register(
  email: string,
  displayName: string,
  password: string,
): Promise<AuthResponse> {
  return request('/api/auth/register', {
    method: 'POST',
    body: { email, displayName, password },
  })
}

export function login(email: string, password: string): Promise<AuthResponse> {
  return request('/api/auth/login', {
    method: 'POST',
    body: { email, password },
  })
}

export function logout(token: string): Promise<void> {
  return request('/api/auth/logout', { method: 'POST', token })
}

export function requestPasswordReset(email: string): Promise<{ message: string }> {
  return request('/api/auth/forgot-password', {
    method: 'POST',
    body: { email },
  })
}

export function resetPassword(token: string, newPassword: string): Promise<{ message: string }> {
  return request('/api/auth/reset-password', {
    method: 'POST',
    body: { token, newPassword },
  })
}

export function getProfile(token: string, signal?: AbortSignal): Promise<UserProfile> {
  return request('/api/users/me', { method: 'GET', token, signal })
}

export function updateProfile(token: string, displayName: string): Promise<UserProfile> {
  return request('/api/users/me', {
    method: 'PATCH',
    token,
    body: { displayName },
  })
}

export function changePassword(
  token: string,
  currentPassword: string,
  newPassword: string,
): Promise<{ message: string }> {
  return request('/api/users/me/password', {
    method: 'POST',
    token,
    body: { currentPassword, newPassword },
  })
}

export function deleteAccount(token: string): Promise<void> {
  return request('/api/users/me', { method: 'DELETE', token })
}

export function getSettings(token: string, signal?: AbortSignal): Promise<UserSettings> {
  return request('/api/users/me/settings', { method: 'GET', token, signal })
}

export function updateSettings(
  token: string,
  settings: UpdateUserSettingsInput,
): Promise<UserSettings> {
  return request('/api/users/me/settings', {
    method: 'PATCH',
    token,
    body: settings,
  })
}

export function getFamilies(token: string, signal?: AbortSignal): Promise<Family[]> {
  return request('/api/families', { method: 'GET', token, signal })
}

export function createFamily(token: string, name: string): Promise<Family> {
  return request('/api/families', { method: 'POST', token, body: { name } })
}

function isFamily(value: unknown): value is Family {
  return (
    typeof value === 'object' &&
    value !== null &&
    'id' in value &&
    typeof value.id === 'number' &&
    'name' in value &&
    typeof value.name === 'string'
  )
}

function isFamilyMember(value: unknown): value is FamilyMember {
  return (
    typeof value === 'object' &&
    value !== null &&
    'id' in value &&
    typeof value.id === 'number' &&
    'name' in value &&
    typeof value.name === 'string' &&
    'relationship' in value &&
    typeof value.relationship === 'string' &&
    'membershipRole' in value &&
    typeof value.membershipRole === 'string'
  )
}

function isBrand(value: unknown): value is Brand {
  return (
    typeof value === 'object' &&
    value !== null &&
    'id' in value &&
    typeof value.id === 'number' &&
    'name' in value &&
    typeof value.name === 'string' &&
    'websiteUrl' in value &&
    (typeof value.websiteUrl === 'string' || value.websiteUrl === null)
  )
}

function isSize(value: unknown): value is Size {
  return (
    typeof value === 'object' &&
    value !== null &&
    'id' in value &&
    typeof value.id === 'number' &&
    'brandId' in value &&
    typeof value.brandId === 'number' &&
    'category' in value &&
    typeof value.category === 'string' &&
    'sizeSystem' in value &&
    typeof value.sizeSystem === 'string' &&
    'label' in value &&
    typeof value.label === 'string' &&
    'sortOrder' in value &&
    typeof value.sortOrder === 'number'
  )
}

function isPurchase(value: unknown): value is Purchase {
  return (
    typeof value === 'object' &&
    value !== null &&
    'id' in value &&
    typeof value.id === 'number' &&
    'familyMemberId' in value &&
    typeof value.familyMemberId === 'number' &&
    'sizeId' in value &&
    typeof value.sizeId === 'number' &&
    'productName' in value &&
    typeof value.productName === 'string' &&
    'purchasedOn' in value &&
    typeof value.purchasedOn === 'string' &&
    'price' in value &&
    (typeof value.price === 'number' || value.price === null) &&
    'currencyCode' in value &&
    typeof value.currencyCode === 'string'
  )
}

function isNote(value: unknown): value is Note {
  return (
    typeof value === 'object' &&
    value !== null &&
    'id' in value &&
    typeof value.id === 'number' &&
    'familyId' in value &&
    typeof value.familyId === 'number' &&
    'authorUserId' in value &&
    (typeof value.authorUserId === 'number' || value.authorUserId === null) &&
    'familyMemberId' in value &&
    (typeof value.familyMemberId === 'number' || value.familyMemberId === null) &&
    'purchaseId' in value &&
    (typeof value.purchaseId === 'number' || value.purchaseId === null) &&
    'measurementId' in value &&
    (typeof value.measurementId === 'number' || value.measurementId === null) &&
    'body' in value &&
    typeof value.body === 'string' &&
    'createdAt' in value &&
    typeof value.createdAt === 'string' &&
    'updatedAt' in value &&
    typeof value.updatedAt === 'string'
  )
}

function isMeasurement(value: unknown): value is Measurement {
  return (
    typeof value === 'object' &&
    value !== null &&
    'id' in value &&
    typeof value.id === 'number' &&
    'familyMemberId' in value &&
    typeof value.familyMemberId === 'number' &&
    'measurementType' in value &&
    typeof value.measurementType === 'string' &&
    'value' in value &&
    typeof value.value === 'number' &&
    'unit' in value &&
    typeof value.unit === 'string' &&
    'measuredAt' in value &&
    typeof value.measuredAt === 'string' &&
    'note' in value &&
    (typeof value.note === 'string' || value.note === null) &&
    'createdAt' in value &&
    typeof value.createdAt === 'string' &&
    'updatedAt' in value &&
    typeof value.updatedAt === 'string'
  )
}

function isMemberBrandSize(value: unknown): value is MemberBrandSize {
  return (
    typeof value === 'object' &&
    value !== null &&
    'id' in value &&
    typeof value.id === 'number' &&
    'familyMemberId' in value &&
    typeof value.familyMemberId === 'number' &&
    'brandId' in value &&
    typeof value.brandId === 'number' &&
    'brandName' in value &&
    typeof value.brandName === 'string' &&
    'category' in value &&
    typeof value.category === 'string' &&
    'sizeSystem' in value &&
    typeof value.sizeSystem === 'string' &&
    'label' in value &&
    typeof value.label === 'string' &&
    'createdAt' in value &&
    typeof value.createdAt === 'string' &&
    'updatedAt' in value &&
    typeof value.updatedAt === 'string'
  )
}

async function getList<T>(
  path: string,
  token: string,
  signal: AbortSignal | undefined,
  isItem: (value: unknown) => value is T,
  errorMessage: string,
): Promise<T[]> {
  const body: unknown = await request(path, { method: 'GET', token, signal })
  if (!Array.isArray(body) || !body.every(isItem)) {
    throw new Error(errorMessage)
  }
  return body
}

export async function getFamily(
  familyId: string,
  token: string,
  signal: AbortSignal,
): Promise<Family> {
  const body: unknown = await request(
    `/api/families/${encodeURIComponent(familyId)}`,
    { method: 'GET', token, signal },
  )
  if (!isFamily(body)) throw new Error('The API returned an unexpected family response.')
  return body
}

export async function getFamilyMembers(
  familyId: string,
  token: string,
  signal: AbortSignal,
): Promise<FamilyMember[]> {
  const body: unknown = await request(
    `/api/families/${encodeURIComponent(familyId)}/members`,
    { method: 'GET', token, signal },
  )
  if (!Array.isArray(body) || !body.every(isFamilyMember)) {
    throw new Error('The API returned an unexpected members response.')
  }

  return body
}

export async function getFamilyMember(
  familyId: string,
  memberId: number,
  token: string,
  signal?: AbortSignal,
): Promise<FamilyMember> {
  const body: unknown = await request(
    `/api/families/${encodeURIComponent(familyId)}/members/${encodeURIComponent(memberId)}`,
    { method: 'GET', token, signal },
  )
  if (!isFamilyMember(body)) {
    throw new Error('The API returned an unexpected family member response.')
  }
  return body
}

export function getMemberMeasurements(
  familyId: string,
  memberId: number,
  token: string,
  signal?: AbortSignal,
): Promise<Measurement[]> {
  return getList(
    `/api/families/${encodeURIComponent(familyId)}/members/${encodeURIComponent(memberId)}/measurements`,
    token,
    signal,
    isMeasurement,
    'The API returned an unexpected measurements response.',
  )
}

export async function addMemberMeasurement(
  familyId: string,
  memberId: number,
  token: string,
  measurement: MeasurementInput,
): Promise<Measurement> {
  const body: unknown = await request(
    `/api/families/${encodeURIComponent(familyId)}/members/${encodeURIComponent(memberId)}/measurements`,
    { method: 'POST', token, body: measurement },
  )
  if (!isMeasurement(body)) {
    throw new Error('The API returned an unexpected measurement response.')
  }
  return body
}

export async function updateMemberMeasurement(
  familyId: string,
  memberId: number,
  measurementId: number,
  token: string,
  measurement: MeasurementInput,
): Promise<Measurement> {
  const body: unknown = await request(
    `/api/families/${encodeURIComponent(familyId)}/members/${encodeURIComponent(memberId)}/measurements/${encodeURIComponent(measurementId)}`,
    { method: 'PATCH', token, body: measurement },
  )
  if (!isMeasurement(body)) {
    throw new Error('The API returned an unexpected measurement response.')
  }
  return body
}

export function deleteMemberMeasurement(
  familyId: string,
  memberId: number,
  measurementId: number,
  token: string,
): Promise<void> {
  return request(
    `/api/families/${encodeURIComponent(familyId)}/members/${encodeURIComponent(memberId)}/measurements/${encodeURIComponent(measurementId)}`,
    { method: 'DELETE', token },
  )
}

export async function addFamilyMember(
  familyId: string,
  token: string,
  member: CreateFamilyMember,
): Promise<FamilyMember> {
  const body: unknown = await request(
    `/api/families/${encodeURIComponent(familyId)}/members`,
    { method: 'POST', token, body: member },
  )
  if (!isFamilyMember(body)) {
    throw new Error('The API returned an unexpected family member response.')
  }
  return body
}

export async function updateFamilyMember(
  familyId: string,
  memberId: number,
  token: string,
  member: CreateFamilyMember,
): Promise<FamilyMember> {
  const body: unknown = await request(
    `/api/families/${encodeURIComponent(familyId)}/members/${encodeURIComponent(memberId)}`,
    { method: 'PATCH', token, body: member },
  )
  if (!isFamilyMember(body)) {
    throw new Error('The API returned an unexpected family member response.')
  }
  return body
}

export function deleteFamilyMember(
  familyId: string,
  memberId: number,
  token: string,
): Promise<void> {
  return request(
    `/api/families/${encodeURIComponent(familyId)}/members/${encodeURIComponent(memberId)}`,
    { method: 'DELETE', token },
  )
}

export function getBrands(token: string, signal: AbortSignal): Promise<Brand[]> {
  return getList(
    '/api/brands',
    token,
    signal,
    isBrand,
    'The API returned an unexpected brands response.',
  )
}

export async function createBrand(token: string, name: string): Promise<Brand> {
  const body: unknown = await request('/api/brands', {
    method: 'POST',
    token,
    body: { name },
  })
  if (!isBrand(body)) throw new Error('The API returned an unexpected brand response.')
  return body
}

export async function updateBrand(
  token: string,
  brandId: number,
  name: string,
): Promise<Brand> {
  const body: unknown = await request(
    `/api/brands/${encodeURIComponent(brandId)}`,
    { method: 'PATCH', token, body: { name } },
  )
  if (!isBrand(body)) throw new Error('The API returned an unexpected brand response.')
  return body
}

export function deleteBrand(token: string, brandId: number): Promise<void> {
  return request(`/api/brands/${encodeURIComponent(brandId)}`, {
    method: 'DELETE',
    token,
  })
}

export function getBrandSizes(
  brandId: number,
  token: string,
  signal: AbortSignal,
): Promise<Size[]> {
  return getList(
    `/api/brands/${encodeURIComponent(brandId)}/sizes`,
    token,
    signal,
    isSize,
    'The API returned an unexpected sizes response.',
  )
}

export type SizeInput = {
  category: string
  sizeSystem: string
  label: string
  sortOrder?: number
}

export async function createBrandSize(
  brandId: number,
  token: string,
  size: SizeInput,
): Promise<Size> {
  const body: unknown = await request(
    `/api/brands/${encodeURIComponent(brandId)}/sizes`,
    { method: 'POST', token, body: size },
  )
  if (!isSize(body)) throw new Error('The API returned an unexpected size response.')
  return body
}

export async function updateBrandSize(
  sizeId: number,
  token: string,
  size: Partial<SizeInput>,
): Promise<Size> {
  const body: unknown = await request(
    `/api/sizes/${encodeURIComponent(sizeId)}`,
    { method: 'PATCH', token, body: size },
  )
  if (!isSize(body)) throw new Error('The API returned an unexpected size response.')
  return body
}

export function deleteBrandSize(sizeId: number, token: string): Promise<void> {
  return request(`/api/sizes/${encodeURIComponent(sizeId)}`, {
    method: 'DELETE',
    token,
  })
}

export function getFamilyPurchases(
  familyId: string,
  token: string,
  signal: AbortSignal,
): Promise<Purchase[]> {
  return getList(
    `/api/families/${encodeURIComponent(familyId)}/purchases`,
    token,
    signal,
    isPurchase,
    'The API returned an unexpected purchases response.',
  )
}

export async function createFamilyPurchase(
  familyId: string,
  token: string,
  purchase: PurchaseInput,
): Promise<Purchase> {
  const body: unknown = await request(
    `/api/families/${encodeURIComponent(familyId)}/purchases`,
    { method: 'POST', token, body: purchase },
  )
  if (!isPurchase(body)) throw new Error('The API returned an unexpected purchase response.')
  return body
}

export async function updateFamilyPurchase(
  familyId: string,
  purchaseId: number,
  token: string,
  purchase: PurchaseInput,
): Promise<Purchase> {
  const body: unknown = await request(
    `/api/families/${encodeURIComponent(familyId)}/purchases/${encodeURIComponent(purchaseId)}`,
    { method: 'PATCH', token, body: purchase },
  )
  if (!isPurchase(body)) throw new Error('The API returned an unexpected purchase response.')
  return body
}

export function deleteFamilyPurchase(
  familyId: string,
  purchaseId: number,
  token: string,
): Promise<void> {
  return request(
    `/api/families/${encodeURIComponent(familyId)}/purchases/${encodeURIComponent(purchaseId)}`,
    { method: 'DELETE', token },
  )
}

export function getFamilyNotes(
  familyId: string,
  token: string,
  signal?: AbortSignal,
): Promise<Note[]> {
  return getList(
    `/api/families/${encodeURIComponent(familyId)}/notes`,
    token,
    signal,
    isNote,
    'The API returned an unexpected notes response.',
  )
}

export async function createFamilyNote(
  familyId: string,
  token: string,
  purchaseId: number,
  body: string,
): Promise<Note> {
  const note: unknown = await request(
    `/api/families/${encodeURIComponent(familyId)}/notes`,
    { method: 'POST', token, body: { purchaseId, body } },
  )
  if (!isNote(note)) throw new Error('The API returned an unexpected note response.')
  return note
}

export async function updateFamilyNote(
  familyId: string,
  noteId: number,
  token: string,
  body: string,
): Promise<Note> {
  const note: unknown = await request(
    `/api/families/${encodeURIComponent(familyId)}/notes/${encodeURIComponent(noteId)}`,
    { method: 'PATCH', token, body: { body } },
  )
  if (!isNote(note)) throw new Error('The API returned an unexpected note response.')
  return note
}

export function deleteFamilyNote(
  familyId: string,
  noteId: number,
  token: string,
): Promise<void> {
  return request(
    `/api/families/${encodeURIComponent(familyId)}/notes/${encodeURIComponent(noteId)}`,
    { method: 'DELETE', token },
  )
}

export function getMemberBrandSizes(
  familyId: string,
  memberId: number,
  token: string,
  signal?: AbortSignal,
): Promise<MemberBrandSize[]> {
  return getList(
    `/api/families/${encodeURIComponent(familyId)}/members/${encodeURIComponent(memberId)}/sizes`,
    token,
    signal,
    isMemberBrandSize,
    'The API returned an unexpected family member sizes response.',
  )
}

export async function createMemberBrandSize(
  familyId: string,
  memberId: number,
  token: string,
  size: MemberBrandSizeInput,
): Promise<MemberBrandSize> {
  const body: unknown = await request(
    `/api/families/${encodeURIComponent(familyId)}/members/${encodeURIComponent(memberId)}/sizes`,
    { method: 'POST', token, body: size },
  )
  if (!isMemberBrandSize(body)) {
    throw new Error('The API returned an unexpected family member size response.')
  }
  return body
}

export async function updateMemberBrandSize(
  familyId: string,
  memberId: number,
  memberSizeId: number,
  token: string,
  size: MemberBrandSizeInput,
): Promise<MemberBrandSize> {
  const body: unknown = await request(
    `/api/families/${encodeURIComponent(familyId)}/members/${encodeURIComponent(memberId)}/sizes/${encodeURIComponent(memberSizeId)}`,
    { method: 'PATCH', token, body: size },
  )
  if (!isMemberBrandSize(body)) {
    throw new Error('The API returned an unexpected family member size response.')
  }
  return body
}

export function deleteMemberBrandSize(
  familyId: string,
  memberId: number,
  memberSizeId: number,
  token: string,
): Promise<void> {
  return request(
    `/api/families/${encodeURIComponent(familyId)}/members/${encodeURIComponent(memberId)}/sizes/${encodeURIComponent(memberSizeId)}`,
    { method: 'DELETE', token },
  )
}
