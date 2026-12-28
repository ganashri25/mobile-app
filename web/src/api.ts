export type FamilyMember = {
  id: number
  name: string
  relationship: string
}

export type UserProfile = {
  id: number
  email: string
  displayName: string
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

  constructor(message: string, status: number) {
    super(message)
    this.name = 'ApiError'
    this.status = status
  }
}

async function request<T>(
  path: string,
  options: {
    method: 'GET' | 'POST'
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
    throw new Error('Could not reach Familygrid. Check your connection and try again.')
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
    const message =
      typeof payload === 'object' &&
      payload !== null &&
      'message' in payload &&
      typeof payload.message === 'string'
        ? payload.message
        : `Familygrid returned HTTP ${response.status}.`
    throw new ApiError(message, response.status)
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
    typeof value.relationship === 'string'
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

async function getList<T>(
  path: string,
  token: string,
  signal: AbortSignal,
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

export function getBrands(token: string, signal: AbortSignal): Promise<Brand[]> {
  return getList(
    '/api/brands',
    token,
    signal,
    isBrand,
    'The API returned an unexpected brands response.',
  )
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
