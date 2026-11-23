# Authentication security notes

## Controls present

- Supabase Auth handles password hashing, email confirmation, reset tokens, provider identity and refresh-token rotation.
- Supabase SSR uses PKCE and cookie storage; the server callback exchanges the authorization code and writes session cookies onto its redirect.
- OAuth return URLs are parsed as same-origin local paths. Backslashes, encoded separators/control characters, protocol-relative paths, external origins and callback loops are rejected.
- The Vercel flow moves to the canonical origin before OAuth begins, preserving the origin-bound PKCE transaction. Local loopback origins remain local.
- Direct Spotify authorization uses a high-entropy verifier, SHA-256 `S256`, transaction `state`, a single-use authorization code, and a same-tab transaction record. Linking verifies the Spotify profile ID and current Audiva user.
- RLS is enabled on the application tables in the checked-in SQL. Owner/participant policies, narrow column grants, and `security definer` functions with empty `search_path` are used. Storage buckets are intended to be private and scoped by user/conversation paths.
- Supabase service-role credentials and EmailJS private credentials are not referenced by frontend code. `.env` is ignored by Git; inspect names/ignore status before deployment, never print values in logs.
- EmailJS's hook verifies the standard webhook signature before sending. Supabase remains the OTP authority.

## Residual risks and decisions

1. **Spotify browser token exposure (medium):** direct Spotify access and refresh tokens are held in `sessionStorage`, which JavaScript on the origin can read. PKCE protects the authorization-code exchange, not a stolen bearer/refresh token. This is a client-only architecture trade-off; a server-side token broker/BFF with HttpOnly storage would reduce exposure but changes the architecture and deployment model. Keep XSS defenses strong, never render untrusted HTML, and avoid logging tokens.
2. **Client pages are not server-gated (medium):** the interaction gate is not access control. Supabase RLS must be the data boundary, and every new server route must authenticate/authorize independently. The app intentionally retains offline/local features, so this audit did not blanket-redirect all pages to sign-in.
3. **Dashboard state cannot be proven from the repository (high operational dependency):** the exact Google/Supabase/Spotify redirect allow-lists, provider client secrets, email-confirmation policy, OTP settings, and deployed Vercel environment values require read-only review in the provider consoles. See the manual checklist in the audit report.
4. **Discovery metadata privacy (fixed in SQL, pending deployment):** three `SECURITY DEFINER` profile lookup functions previously returned bio/avatar values for profiles that were discoverable for friend requests even when those fields were not public. Migration 008 masks those fields until public visibility or friendship and excludes private profiles from discovery. Apply the migration before calling this closed.
5. **Local Auth outage:** session refresh is best-effort and preserves local identity on network failure. A server request cannot prove a remote session while offline; cloud reads and RLS operations still fail closed at Supabase.

## OWASP / protocol review

- OAuth 2.0 authorization code with PKCE is used for Google via Supabase and for direct Spotify API access.
- OIDC identity is delegated to Supabase's Google provider; Audiva does not parse an ID token itself.
- State/verifier transaction binding is required for the direct Spotify flow; provider code/state are not trusted without matching the stored transaction.
- Redirect destinations must be exact app callback origins in provider dashboards and local relative paths inside callback handlers.
- Tokens in browser storage remain the main deviation from OWASP's preferred HttpOnly/BFF model.

No claim of a formal OWASP certification or external penetration test is made.
