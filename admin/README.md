# ComeetiOnline staff dashboard

Next.js 16 (App Router) dashboard for staff: CNIC review, users, and the competition editor. All data is demonstration data until the business model is approved.

## Security model

- **Accounts:** invitation only. Staff sign in with email and password, then a TOTP code from an authenticator app (enrolment on first sign-in). The proxy (`src/proxy.ts`) sends every staff page to `/mfa` until the session is at MFA level (`aal2`).
- **Server-side checks:** `requireStaff()` (`src/lib/auth.ts`) checks the role on every page and action. The database checks role and MFA again in RLS and in the staff functions; it is the real gate.
- **CNIC images:** never loaded with a page. "Open CNIC images" calls the `identity-view` Edge Function. It returns 60-second links and logs every view (staff, file, time, IP) to `document_access_log` and `audit_log`.
- **Masked phone numbers:** staff see masked numbers only (`+92 3** ***4567`).
- **Keys:** the app holds only the public Supabase URL and the publishable key. The service-role key never goes here.

| Role | Modules |
|---|---|
| support | Overview, Users |
| verification_staff | Overview, CNIC review, Users |
| editor | Overview, Competitions |
| admin | everything |

## Run locally

```
cp .env.example .env.local      # fill in the Supabase URL and publishable key
npm install
npm run dev                     # http://localhost:3000
```

## Checks

```
npm run lint
npm run typecheck
npm test                        # unit tests (Vitest)
npm run build
npx playwright test             # end-to-end, needs `supabase start` and SUPABASE_SERVICE_ROLE_KEY (test setup only)
```

CI runs all of these. The end-to-end job starts a full local Supabase stack.
