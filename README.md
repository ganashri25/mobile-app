# Familygrid starter

Familygrid is split into four independent projects:

- `mobile/` — Flutter mobile app
- `backend/` — Kotlin/Ktor REST API
- `web/` — React Native Web frontend (Vite + React)
- `database/` — PostgreSQL schema and local Docker Compose service

## Run locally

Prerequisites: Flutter, Java 17 or newer, Gradle, Node.js/npm, and Docker Desktop with Docker Compose.

Use a separate terminal for each service. Start every step from the repository root.

1. Start PostgreSQL:

   ```powershell
   cd database
   Copy-Item .env.example .env
   # Generate two strong local passwords and replace the placeholders in .env.
   docker compose up -d
   ```

2. Start the Kotlin API:

   ```powershell
   $localDb = Get-Content .\database\.env | ConvertFrom-StringData
   $env:DB_URL = 'jdbc:postgresql://localhost:5432/familygrid'
   $env:DB_SSL_MODE = 'disable'
   $env:DB_USER = 'familygrid_app'
   $env:DB_PASSWORD = $localDb.FAMILYGRID_APP_PASSWORD
   $env:JWT_SECRET = (python -c "import secrets; print(secrets.token_urlsafe(48))")
   cd backend
   .\gradlew.bat run
   ```

   The API listens on `http://localhost:8080`. It requires database credentials and a `JWT_SECRET` of at least 32 UTF-8 bytes. Configure authenticated SMTP settings to enable Forgot Password; without them, the endpoint explicitly reports that recovery is unavailable. See [backend/README.md](./backend/README.md) for auth routes, bearer-token use, and verified TLS settings outside local development.

3. Start the web app:

   ```powershell
   cd web
   npm install
   npm run dev
   ```

   Open the URL Vite prints (normally `http://localhost:5173`). Copy `web/.env.example` to `web/.env.local` to override the API URL.

4. Run the mobile app:

   ```powershell
   cd mobile
   flutter create --platforms android --project-name familygrid_mobile .
   flutter pub get
   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080
   ```

   Before running on Android over local HTTP, allow cleartext traffic in the generated debug manifest as described in `mobile/README.md`. `10.0.2.2` reaches the host computer from the Android emulator. For a physical device, use the computer's LAN IP address.

The API exposes public registration/login routes and requires bearer authentication for other `/api` endpoints. PostgreSQL migrations in `database/init/` create users, families, family members, measurements, brands, sizes, purchases, and notes. Local admin and API passwords are provided only through an ignored `database/.env`; never reuse local credentials in a deployed environment.

## Familygrid design system

The mobile and web clients share the same high-contrast palette: Deep Navy `#16213E`, Teal `#0F766E`, Mint `#5EEAD4`, Cream `#FFF8ED`, and Coral `#F97360`. Navy and Teal carry readable text; Mint and Coral provide clear accents and controls.
