# Familygrid web

React frontend with React Router navigation, React Native Web pressable actions, and a Vite development/build workflow.

The shared web palette values live in `src/theme.ts` and the matching CSS theme. They are applied across the home, family, loading/error/empty states, and not-found page. Navy and Teal are used for readable text, with Mint and Coral reserved for high-contrast accents and controls.

Signup, login, logout, and password recovery call the Kotlin API's `/api/auth` routes. The authenticated family dashboard reads family members and purchases from the selected family's `/api/families` routes, and reads brands and saved sizes from `/api/brands`; browser code does not connect directly to PostgreSQL or substitute sample family data. Dashboard navigation opens the member, size, brand, and purchase lists. The bearer token is kept in memory, so a page refresh requires signing in again.

```powershell
npm install
npm run dev
```

The default API URL is `http://localhost:8080`. Copy `.env.example` to `.env.local` to set `VITE_API_BASE_URL` for another API host. Run `npm run build` for a production build and `npm run lint` for lint checks.
