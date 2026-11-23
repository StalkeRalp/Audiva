# Audiva authentication audit report

**Audit date:** 2026-11-23  
**Scope:** repository code and checked-in Supabase SQL for signup, login, email verification, password reset, Google and Spotify OAuth, session lifecycle, redirect handling, RLS, storage policy definitions, and deployment configuration.  
**Safety:** no real account was created, no OTP/email was sent, no real session was revoked, and no production database data was changed.

## Executive result

The main flow uses Supabase Auth with `@supabase/ssr`, PKCE callbacks, a fixed home destination, and RLS. This audit found gaps in server-side refresh, root-level OAuth callback fallback handling, Spotify token cleanup, Spotify account-link transaction binding, redirect validation, and profile RPC privacy. Code fixes and an additive SQL migration were prepared. Automated pure-function tests and lint/build checks are recorded below.

The implementation is **not declared fully validated in local OAuth or production**: real provider sign-ins require interactive Google/Spotify accounts and the live provider allow-lists. Those external checks were not simulated. The SQL privacy migration is not applied to the live Supabase project.

## Findings and corrections

| ID | Severity | Finding | Correction/status |
|---|---|---|---|
| AUTH-01 | High | The Next 16 Proxy previously did not refresh SSR session cookies, so server-side sessions could age out even when the browser still had a session. | Fixed: Proxy calls `auth.getClaims()` only when Supabase auth cookies are present, forwards refreshed cookies, and fails open only for transient/offline request rendering. Database access remains RLS-protected. |
| AUTH-02 | High operational | OAuth can arrive at the site root if Supabase uses its default Site URL after a redirect allow-list mismatch. The landing page did not exchange that code. | Fixed: root OAuth codes are forwarded, with the original query, to `/auth/callback`; response is non-cacheable. Configure the exact allow-list entry anyway. |
| AUTH-03 | High | Spotify access/refresh credentials in `sessionStorage` survived Supabase sign-out, allowing a later account in the same tab to reuse the old Spotify authorization. | Fixed: `SIGNED_OUT` clears Spotify token, pending PKCE and resume keys. A Spotify `invalid_grant` still clears rejected credentials; network errors preserve them. |
| AUTH-04 | Medium | A Spotify PKCE transaction did not carry the initiating Audiva user ID through callback, so the account could change during the flow before association. | Fixed: callback preserves `expectedUserId` and onboarding verifies it against the current Supabase session before linking. |
| AUTH-05 | Medium | Redirect sanitizers rejected external/protocol-relative URLs but did not reject backslashes or encoded separators/control characters in every client-side path. | Fixed: a shared sanitizer rejects ambiguous path forms, external origins, callback loops and bad OAuth return paths; server callback uses the same helper. |
| AUTH-06 | Medium (pending SQL) | Profile discovery `SECURITY DEFINER` RPCs returned bio/avatar for discoverable friends-only/private profiles, bypassing the intended profile field visibility. | Fixed in `supabase/sql/008_profile_privacy_hardening.sql`; **must be reviewed and run in Supabase**. Public profiles remain complete; private fields are masked until friendship/public visibility. |
| AUTH-07 | Medium residual | Direct Spotify bearer/refresh tokens are JavaScript-readable in tab `sessionStorage`. A same-origin XSS could steal them. | Documented residual. PKCE does not protect a token after issue. Moving these to HttpOnly server storage needs a token broker/BFF and is an architecture change. |
| AUTH-08 | Medium residual | Most pages are client-rendered and the interaction gate is not server route authorization. | Documented: private cloud rows are protected by RLS and server APIs must authorize independently. Blanket route redirects were avoided to preserve local/offline use. |
| AUTH-09 | Manual | Provider and deployment dashboard settings cannot be inferred from source. | Exact local/prod checklist is in `CONFIGURATION.md`; live settings remain unverified. |

## Reviewed flows

- Signup uses Supabase `signUp`, OTP via the Supabase Send Email Hook, and `verifyOtp(type: signup)`. The client does not validate OTPs itself. Unverified sessions are cleared.
- Email/password login rejects unconfirmed email identities and routes successful login toward the required Spotify link/consent step, then home.
- Password recovery uses a callback exchange before `updateUser`; generic delivery text avoids confirming account existence.
- Google uses Supabase OAuth + PKCE, with a server callback code exchange and same-site return path.
- Direct Spotify authorization uses S256 PKCE, state validation, token refresh handling and session-tab storage. Linked identity is checked using Spotify `/me` and a unique `provider_user_id` database constraint.
- Supabase user cookies persist/refresh in SSR; auth events restore the client store and synchronize tabs. Offline errors preserve a known local identity, but do not grant cloud access without a valid server token.
- Sign-out uses Supabase `signOut`, clears UI/social state through the auth event, and now clears Spotify credentials.
- SQL review: application tables have RLS enabled in 003; grants are narrowed; friend/conversation/playlist functions use `security definer` with `search_path=''`; storage policy SQL expects private buckets and user/conversation folder ownership. The 008 migration also revokes client execution from trigger-only functions.

## Tests and checks

| Check | Result | Meaning |
|---|---|---|
| `npm run test:auth` | **Passed** (2026-11-23; 7 test cases, 0 failures) | Covers local/prod origin resolution, redirect sanitization, root-code forwarding condition, and Spotify state comparison. These are deterministic unit tests; they make no provider network calls. |
| Targeted ESLint | **Passed** (2026-11-23) | Auth service/provider, callback routes, onboarding, Spotify service, Proxy, helpers and tests. Lint does not establish provider connectivity. |
| `git diff --check` | **Passed** (2026-11-23) | No whitespace errors in the working diff. |
| Local HTTP root-callback smoke check | **Passed** (2026-11-23) | `GET http://127.0.0.1:3001/?code=audiva-audit-placeholder` returned `307`, `Cache-Control: no-store`, and `Location: /auth/callback?code=audiva-audit-placeholder`. The placeholder was not followed or exchanged with Supabase. |
| `npm run build` | **Failed for environment/network reasons** (2026-11-23) | Turbopack first could not fetch Google Geist fonts; an escalated retry hit a Turbopack process/port permission panic. A Webpack build retry also failed when `next/font` timed out fetching Google Fonts (`ETIMEDOUT`/`ENETUNREACH`). Production build is therefore **not verified**. |
| Local OAuth end-to-end | Not validated | Requires an interactive provider account and working Supabase local redirect allow-list. The HTTP smoke check only covers the root callback forwarding, not a real code exchange. No real sign-in was performed. |
| Production OAuth end-to-end | Not validated | Requires access to the deployed site and provider consoles; no production account/session was used. |
| SQL migration 008 in Supabase | Not applied | Review and apply manually; no live data/schema mutation was performed during the audit. |

Never interpret unit tests or the local root-callback smoke check as proof that Google, Spotify, OTP email delivery, production callback configuration, or the full server rendering/build works end to end.

## Manual actions required

1. Supabase Auth URL Configuration: confirm the production Site URL matches the actual canonical Audiva domain; allow `https://audiva-tau.vercel.app/auth/callback`, `http://localhost:3001/auth/callback`, and `http://127.0.0.1:3001/auth/callback` (replace the production URL if the canonical domain differs).
2. Google Cloud OAuth client: authorized redirect URI `https://<project-ref>.supabase.co/auth/v1/callback`; verify exact match, consent screen, test-user restrictions, and production publishing status.
3. Spotify Developer Dashboard: direct app callback `https://audiva-tau.vercel.app/spotify/callback` and loopback `http://127.0.0.1:3001/spotify/callback`; if Spotify is enabled as Supabase provider, also register the Supabase callback URI.
4. Vercel: set `NEXT_PUBLIC_SITE_URL` to the stable production domain in Production and Preview; confirm Supabase public URL/key and Spotify client ID are present; keep EmailJS private/hook secrets in Supabase Function secrets.
5. Supabase SQL Editor: review and run `supabase/sql/008_profile_privacy_hardening.sql` after SQL 001–007.
6. Test signup, OTP resend/expiry, recovery, Google refusal/success, Spotify refusal/success, account mismatch, sign-out in multiple tabs, expired session refresh, offline/reconnect, and direct access to social/cloud data with two test accounts. Use test accounts only and remove them afterward if desired.

## References

- [Supabase Auth redirect URLs](https://supabase.com/docs/guides/auth/redirect-urls)
- [Supabase SSR with Next.js](https://supabase.com/docs/guides/auth/server-side/nextjs)
- [Supabase PKCE flow](https://supabase.com/docs/guides/auth/sessions/pkce-flow)
- [Google OpenID Connect](https://developers.google.com/identity/openid-connect/openid-connect)
- [Spotify Authorization Code with PKCE](https://developer.spotify.com/documentation/web-api/tutorials/code-pkce-flow)
- [Spotify redirect URIs](https://developer.spotify.com/documentation/web-api/concepts/redirect_uri)
- [OWASP OAuth 2.0 Cheat Sheet](https://cheatsheetseries.owasp.org/cheatsheets/OAuth2_Cheat_Sheet.html)
- [OWASP Session Management Cheat Sheet](https://cheatsheetseries.owasp.org/cheatsheets/Session_Management_Cheat_Sheet.html)
