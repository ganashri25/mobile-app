# Familygrid PostgreSQL

## Local development

Copy `.env.example` to `.env`, replace both password placeholders with different unique values, then start PostgreSQL. Generate strong local values (run twice) with:

```powershell
python -c "import secrets; print(secrets.token_urlsafe(32))"
```

Keep the generated values in the ignored `.env` file; do not put real passwords in source control.

```powershell
Copy-Item .env.example .env
# Edit .env and set POSTGRES_PASSWORD and FAMILYGRID_APP_PASSWORD.
docker compose up -d
```

The database port binds to `127.0.0.1` only. `familygrid_admin` owns the database and is used only for initialization/migrations. The API connects as the separate `familygrid_app` role, which has no schema or role administration privileges. It receives only the table/column grants required by the API, including password-hash access solely for login verification; password hashes are never returned by API models. Both roles use SCRAM-SHA-256 password authentication.

## Schema

`init/001_schema.sql` creates the initial family and member records. `002_family_data.sql` adds:

- `users` with normalized, unique email addresses and a password-hash-only column
- `family_members.user_id` for optional account membership
- `measurements` linked to family members
- `brands` and brand-specific `sizes`
- `family_member_sizes`, which saves one brand/category/size-system size per family member
- `purchases` linked to a family member and a brand size
- `notes` linked to a family and optionally one member, purchase, or measurement

Every entity has an identity primary key and creation/update timestamps. Foreign keys define deletion behavior; checks protect positive measurements, nonnegative prices, normalized email, and nonempty text. Indexes support member history, size lookup, and note feeds. `updated_at` is maintained by a database trigger.

Brand deletion is coordinated by the API in a transaction: it removes catalog sizes and member-specific saved sizes, but refuses to delete a brand when one of its catalog sizes is referenced by a purchase. This preserves purchase history while allowing unused brands to be permanently removed.

Purchase deletion removes notes attached to that purchase in the same API transaction. Other family notes remain untouched.

`003_app_role.sql` creates/rotates the restricted, non-inheriting API role using `FAMILYGRID_APP_PASSWORD` from the container environment. `004_api_access.sql` adds owner/member role data and grants the API role the required application DML privileges and login-only access to `users.password_hash`. `005_auth_security.sql` adds revocable JWT sessions and one-time password-reset tokens. `006_family_member_sizes.sql` adds member-specific brand-size records and grants the API role access. `007_delete_account_permission.sql` grants the API role `DELETE` access on `users` for account deletion. `008_user_settings.sql` adds per-user preferences (`user_settings`) for notifications, measurement units, and theme mode. These init scripts run automatically in numeric order for a new data volume.

For an existing local volume, apply the additive migrations and refresh the role from this directory:

```powershell
docker compose exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" -f /docker-entrypoint-initdb.d/002_family_data.sql -f /docker-entrypoint-initdb.d/003_app_role.sql -f /docker-entrypoint-initdb.d/004_api_access.sql -f /docker-entrypoint-initdb.d/005_auth_security.sql -f /docker-entrypoint-initdb.d/006_family_member_sizes.sql -f /docker-entrypoint-initdb.d/007_delete_account_permission.sql -f /docker-entrypoint-initdb.d/008_user_settings.sql'
```

Back up existing data before running schema migrations. Production deployments should use a managed PostgreSQL service, a secret manager, restricted network rules, and `DB_SSL_MODE=verify-full` with the database CA trusted by the JVM. Never use the local `.env.example` passwords outside a disposable local environment.
