# Familygrid web

React frontend with React Router navigation, React Native Web pressable actions, and a Vite development/build workflow.
The web app uses locally bundled Inter Regular (400), Medium (500), and SemiBold (600) fonts.

The shared web palette values live in `src/theme.ts` and the matching CSS theme. They are applied across the home, family, loading/error/empty states, and not-found page. Navy and Teal are used for readable text, with Mint and Coral reserved for high-contrast accents and controls.

Signup, login, logout, and password recovery call the Kotlin API's `/api/auth` routes. The authenticated family dashboard reads family members and purchases from the selected family's `/api/families` routes, and reads brands and saved sizes from `/api/brands`; browser code does not connect directly to PostgreSQL or substitute sample family data. Dashboard navigation opens the member, size, brand, and purchase lists. Purchase History supports viewing, adding, editing, and confirmed deletion, with product, member, brand size, price, date, and notes persisted through the Kotlin API. Deleting a purchase also removes its attached notes. The family members page supports viewing, adding, editing, and deleting members through authenticated Kotlin API endpoints; deletion requires confirmation and updates the list after the API succeeds. The shared Brands page supports adding, editing, searching, and confirmed deletion through the Kotlin API. Deletion removes a brand's catalog and saved member sizes, but is rejected if one of its sizes is referenced by purchase history. Each member also has measurements and brand sizes pages. Member-specific brand sizes are stored separately from the shared brand-size catalog and support add, edit, and confirmed delete operations through the Kotlin API. The bearer token is kept in memory, so a page refresh requires signing in again.

```powershell
npm install
npm run dev
```

The default API URL is `http://localhost:8080`. Copy `.env.example` to `.env.local` to set `VITE_API_BASE_URL` for another API host. Run `npm run build` for a production build and `npm run lint` for lint checks.
