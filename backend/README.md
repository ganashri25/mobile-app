# Familygrid API

Kotlin/JVM REST API built with Ktor and HikariCP. PostgreSQL must be running and migrations `001`–`008` must be applied before the API starts.

## Local development

From `database/`, copy `.env.example` to `.env`, replace both password placeholders, and run `docker compose up -d`. In a separate PowerShell window from the repository root:

```powershell
$localDb = Get-Content .\database\.env | ConvertFrom-StringData
$env:DB_URL = 'jdbc:postgresql://localhost:5432/familygrid'
$env:DB_SSL_MODE = 'disable'
$env:DB_USER = 'familygrid_app'
$env:DB_PASSWORD = $localDb.FAMILYGRID_APP_PASSWORD
$env:JWT_SECRET = (python -c "import secrets; print(secrets.token_urlsafe(48))")
Set-Location .\backend
.\gradlew.bat run
```

The API requires `DB_URL`, `DB_USER`, and `DB_PASSWORD`; it has no source-code credential defaults. Credentials are passed separately from the JDBC URL. The backend accepts `DB_SSL_MODE=disable` only for loopback hosts. For remote databases it defaults to `verify-full`; production also requires `APP_ENV=production` and verified TLS. Configure the database CA in the JVM trust store for certificate verification.

Set `CORS_ALLOWED_ORIGINS` to a comma-separated list of exact HTTP(S) origins that may call the API from a browser, without paths (for example, `https://ganashri25.github.io`). When unset, only the local development origins `http://localhost:5173` and `http://127.0.0.1:5173` are allowed. The API permits the methods and `Authorization`/`Content-Type` headers used by the clients; it does not enable cross-origin cookies.

Set `JWT_SECRET` to a secret with at least 32 UTF-8 bytes. Keep it outside source control and use the same value across API instances. Tokens are signed bearer tokens with a one-hour lifetime and are revocable at logout; `JWT_ISSUER` and `JWT_AUDIENCE` can optionally override their defaults. Password recovery requires `SMTP_HOST`, `SMTP_USERNAME`, `SMTP_PASSWORD`, `SMTP_FROM`, and `APP_PUBLIC_URL` (HTTPS except for loopback development). SMTP uses authenticated STARTTLS with server identity verification. If SMTP is not configured, forgot-password returns an explicit `503`; no reset link is fabricated. The Hikari pool is bounded, validates connections, sets UTC per connection, and fails startup rather than silently running without PostgreSQL.

Configure SMTP values only through deployment secrets or environment variables. For local development, set `APP_PUBLIC_URL=http://localhost:5173`; the reset link carries its one-time token in the URL fragment so the token is not sent in the initial browser request. Reset tokens are stored as SHA-256 hashes, expire after 15 minutes, can be used once, and changing a password revokes all active sessions.

## Routes

`GET /health` is public. All `/api` endpoints except registration and login require `Authorization: Bearer <accessToken>`.

| Method | Path | Access |
| --- | --- | --- |
| `POST` | `/api/auth/register` | Public; creates an account |
| `POST` | `/api/auth/login` | Public; returns a bearer token |
| `POST` | `/api/auth/logout` | Authenticated; revokes the current bearer token |
| `POST` | `/api/auth/forgot-password` | Public; emails a one-time reset link |
| `POST` | `/api/auth/reset-password` | Public; consumes a one-time reset token |
| `GET`, `PATCH` | `/api/users/me` | Authenticated profile |
| `GET`, `POST` | `/api/families` | List or create a family |
| `GET`, `PATCH`, `DELETE` | `/api/families/{familyId}` | Family members; only the owner may update or delete |
| `GET`, `POST` | `/api/families/{familyId}/members` | List or add family members |
| `GET`, `PATCH`, `DELETE` | `/api/families/{familyId}/members/{memberId}` | Member details; only the owner may update or delete |
| `GET`, `POST` | `/api/families/{familyId}/members/{memberId}/measurements` | Member measurements |
| `GET`, `PATCH`, `DELETE` | `/api/families/{familyId}/members/{memberId}/measurements/{measurementId}` | A member measurement |
| `GET`, `POST` | `/api/families/{familyId}/purchases` | List or add family purchases |
| `GET`, `PATCH`, `DELETE` | `/api/families/{familyId}/purchases/{purchaseId}` | A family purchase |
| `GET`, `POST` | `/api/families/{familyId}/notes` | List or add family notes |
| `GET`, `PATCH`, `DELETE` | `/api/families/{familyId}/notes/{noteId}` | A family note |
| `GET`, `POST` | `/api/brands` | Shared brand catalog |
| `GET`, `PATCH`, `DELETE` | `/api/brands/{brandId}` | A shared brand |
| `GET`, `POST` | `/api/brands/{brandId}/sizes` | Sizes for a brand |
| `GET`, `PATCH`, `DELETE` | `/api/sizes/{sizeId}` | A shared size |

New passwords must contain at least 12 characters and no more than 72 UTF-8 bytes. Family-scoped resources are checked against the caller's membership; owner-only mutations are enforced by the service layer. Brand and size records are global, and any authenticated account can currently change them. Deleting a brand removes its catalog sizes and member-specific saved sizes in one transaction, but returns `409 Conflict` without deleting anything when any size is referenced by purchase history. Deleting a purchase transactionally removes its attached purchase notes as well.

Errors use a JSON object with `code` and `message`. Database details and password hashes are never included in API responses. The web client keeps bearer tokens in memory only (a page refresh requires sign-in again); the mobile client uses platform secure storage. Both send the token on protected requests.

## Tests

Run `.\gradlew.bat test` from `backend/`. Route tests run without PostgreSQL. The Testcontainers integration suite applies all six database init scripts and exercises authenticated CRUD, brand deletion safeguards, and family isolation using the restricted API role; it is automatically skipped when Docker is unavailable.

Database schema and migration details are in `database/README.md`.
