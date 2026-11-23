# Audiva authentication

This folder documents the authentication code currently in the repository. It does not claim that provider dashboards or production credentials have been inspected.

## Architecture

- Supabase Auth is the identity authority for email/password and Google sign-in.
- The web app uses `@supabase/ssr` in both the browser and Next.js server. Browser sessions use Supabase's cookie storage; the Next.js Proxy calls `auth.getClaims()` when an auth cookie is present so expired cookies can be refreshed.
- `/auth/callback` exchanges the one-time Supabase PKCE code with `exchangeCodeForSession` and returns the refreshed cookies on its redirect.
- The callback accepts only a local relative `next` URL. Invalid, protocol-relative, encoded slash/backslash, and callback-loop destinations fall back to `/accueil`.
- The only public Supabase credentials expected by the web bundle are `NEXT_PUBLIC_SUPABASE_URL` and either `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY` or the legacy `NEXT_PUBLIC_SUPABASE_ANON_KEY`. A Supabase service-role key must never be used in browser code or a `NEXT_PUBLIC_` variable.
- Direct Spotify API authorization uses Authorization Code with PKCE. Spotify access and refresh tokens are kept in the current tab's `sessionStorage`; they are not written to the Supabase database. An explicit Audiva sign-out now removes these tab-scoped Spotify credentials.
- Supabase RLS is the data boundary. The client-side interaction gate is a navigation/UX aid, not an authorization boundary. Direct page loads can render app shells; protected database rows must remain inaccessible through RLS.

## Flows

1. **Email sign-up:** `signUp` creates the account. Supabase sends the OTP through its configured Send Email hook (EmailJS in the current deployment). The client does not create or validate OTPs.
2. **Email verification:** `verifyOtp({ type: "signup" })` must return a session and a verified email before the app treats the user as signed in. Unverified sessions are locally cleared.
3. **Email/password sign-in:** `signInWithPassword` is followed by a verified-email check. Successful authentication proceeds through Spotify onboarding when account association/consent is incomplete, then ends at `/accueil`.
4. **Google OAuth:** Supabase starts the provider flow using PKCE and redirects to `/auth/callback`. The OAuth flow begins on the current local origin in development. On Vercel preview aliases it first moves to the stable production domain, before creating the PKCE verifier.
5. **Spotify:** Audiva account sign-in with Spotify is a Supabase provider flow. Separately, Spotify data/streaming authorization uses Audiva's direct PKCE client flow. The latter validates the returned `state`, carries the Audiva user ID through the callback, and checks the same user before showing the consent/link step.
6. **Password recovery:** `resetPasswordForEmail` points to `/auth/callback?next=/authentification/reinitialiser`; only a valid recovered session can update the password.
7. **Sign-out:** Supabase sign-out is the authority; its auth event clears the Audiva auth store and Spotify tab credentials. Transient offline session checks preserve the locally restored identity and do not redirect to sign-in.

## Files

- `src/domaines/authentification/services/authService.js`: email, OAuth, password and sign-out operations.
- `src/domaines/authentification/utilitaires/authRedirects.mjs`: pure redirect/origin validation used by the app and tests.
- `src/domaines/authentification/composants/AuthProvider.jsx`: session hydration, verification, refresh-on-focus/online, cross-tab auth event handling.
- `src/services/supabase/client.js` and `server.js`: SSR clients.
- `src/proxy.js`: refreshes Supabase cookie sessions and forwards root-level OAuth codes to the callback.
- `src/app/auth/callback/route.js`: PKCE exchange and safe local redirect.
- `src/domaines/statistiques/services/spotify.js`: direct Spotify PKCE, token refresh, and session storage.
- `supabase/functions/audiva-auth-email/index.ts`: signed Supabase Send Email Hook to EmailJS.
- `supabase/sql/003_rls_policies.sql`: table grants and row policies.
- `supabase/sql/008_profile_privacy_hardening.sql`: additive profile-discovery privacy fix from this audit.

## Configuration and procedures

See [CONFIGURATION.md](./CONFIGURATION.md), [SECURITY.md](./SECURITY.md), and [FLOWS.md](./FLOWS.md). Use [AUDIT_REPORT.md](./AUDIT_REPORT.md) for the findings, test evidence, and manual dashboard steps.

## Automated tests

Run the pure auth boundary tests with:

```sh
npm run test:auth
```

These tests cover redirect validation, localhost vs production origin resolution, root OAuth-code forwarding, and Spotify state validation. They do not perform sign-in, send email, alter a real account, or claim to validate provider dashboards.
