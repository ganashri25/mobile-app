# Familygrid mobile

Flutter mobile client with GoRouter navigation and a small HTTP API client.

The app's shared Material theme is defined in `lib/theme/familygrid_theme.dart` and uses Deep Navy `#16213E`, Teal `#0F766E`, Mint `#5EEAD4`, Cream `#FFF8ED`, and Coral `#F97360`.

Signup, login, logout, and password reset use the Kotlin API's real `/api/auth` endpoints. JWTs are stored with `flutter_secure_storage` using Android Keystore/iOS Keychain-backed storage; passwords are never saved. Set `API_BASE_URL` to the backend URL for the target device, and configure the backend SMTP settings to enable emailed password-reset links. A reset email opens the web reset page; after changing the password, sign in again in the mobile app.

Family dashboards load family members and purchases from authenticated `/api/families` endpoints and brands and saved sizes from `/api/brands`. The dashboard links to member, size, brand, and purchase lists, all backed by the API rather than sample records. The app offers family-space creation when the API returns an empty list and adds members through the backend.

After installing Flutter, generate the Android runner files from this directory:

```powershell
flutter create --platforms android --project-name familygrid_mobile .
```

For local HTTP development, set `android:usesCleartextTraffic="true"` on the generated `<application>` element in `android/app/src/main/AndroidManifest.xml`. Keep this debug-only; use HTTPS in production.

Then run:

```powershell
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080
```

The default API URL targets the host computer from the Android emulator. Use the computer's LAN IP for a physical device.
