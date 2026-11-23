# Authentication flows and failure behavior

## Email/password sign-up

`InscriptionForm` validates the password length/matching in the UI, calls Supabase `signUp`, and requests a Supabase OTP. Supabase remains responsible for password hashing, email verification state, OTP expiry, one-time use, and rate limits. The EmailJS Edge Function is a transport hook and validates the Supabase webhook signature. The client calls `verifyOtp` with type `signup`; only a returned verified session proceeds.

**Failure cases:** duplicate addresses are handled by Supabase; unverified sessions are locally signed out; invalid/expired OTPs remain on the form; resend requests are subject to both the local timer and Supabase's server-side rate limits. A local countdown is not a security control.

## Email/password sign-in

`loginWithEmail` calls `signInWithPassword`. It rejects and signs out local state if the email is not confirmed. Successful sign-in goes to Spotify onboarding with `/accueil` as the fixed destination. Existing Spotify association and data consent are checked; complete accounts proceed to `/accueil` directly. Accounts that have not completed association/consent keep the required onboarding step.

Invalid credentials are displayed without returning account-existence details from the UI. Supabase remains responsible for throttling and credential validation.

## Google OAuth / Supabase PKCE

1. On local loopback, the browser starts OAuth on its current exact origin.
2. On a Vercel preview URL, Audiva first navigates to the stable site origin, before creating the PKCE transaction.
3. `signInWithOAuth` uses Supabase's default PKCE flow, stores the verifier through `@supabase/ssr` cookies, and asks Supabase to return to `/auth/callback`.
4. The route handler exchanges the one-time authorization code, commits refreshed cookies to its redirect, restores the chosen theme cookie, and uses a validated same-site `next` path.
5. If Supabase's fallback Site URL sends a code to `/`, the Next Proxy forwards the original query to `/auth/callback`.

**Refusal/error:** Supabase/Google returns an error instead of a code; the app remains on sign-in. The user is never redirected to an arbitrary external `next` URL. A failed code exchange returns a generic error; network failures keep their own retry message.

## Spotify identity and linked Spotify data

There are two distinct paths:

- Supabase OAuth provider sign-in with Spotify creates/uses an Audiva identity through Supabase.
- Direct Spotify PKCE authorization obtains Spotify API/streaming permissions for the current Audiva account. It stores a random verifier and transaction state in the current tab, validates the returned state and code, and carries the initiating Audiva user ID through the callback. The onboarding screen refuses to associate Spotify if the Audiva session changed.

The onboarding page verifies the Spotify profile via Spotify `/me`, prevents linking a Spotify identity already linked to another Audiva account, stores only the provider user ID and consent metadata in PostgreSQL, and does not store Spotify OAuth tokens in the database. Access/refresh tokens for the direct Spotify flow live in tab-scoped `sessionStorage` and are removed on explicit Supabase sign-out or an explicit `invalid_grant` refresh response.

Spotify Free users can continue after the initial plan explanation. On later logins, a previously linked/consented account proceeds home without showing that explanation repeatedly.

## Password reset

`requestPasswordReset` supplies `/auth/callback?next=/authentification/reinitialiser` as the redirect target. The success message does not confirm whether an email exists. Supabase verifies the one-time recovery link/code and the callback exchanges it for a recovery session. `updatePassword` only succeeds with a valid active session; an expired link returns a request-new-link message.

Configure the Supabase email template to use the `RedirectTo` supplied by Auth and avoid hard-coding a preview or local origin.

## Session renewal, tabs, offline and logout

The browser Supabase client stores SSR-compatible auth cookies. `AuthProvider` restores the local session, subscribes to auth events, reacts to online/focus/visibility changes, and does not clear a known user during a transient offline error. The Next Proxy refreshes/validates cookie claims on requests with Supabase auth cookies. RLS remains responsible for rejecting expired/invalid access tokens at data access.

Supabase auth events synchronize state across tabs. On explicit sign-out, the app clears its user store and Spotify tab tokens. On an offline outage, the UI can retain local identity and local media metadata; network-backed Supabase/Spotify operations can fail until connectivity returns.

## Route and data protection

The UI gate redirects unauthenticated user interactions to sign-in, but it is not a route security boundary. Most pages are client-side and can render their shell on direct navigation. Private cloud data is protected by Supabase RLS and storage policies; APIs that proxy Spotify require a bearer token. Do not rely on hiding a route or button as authorization.
