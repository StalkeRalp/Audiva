import { getSupabaseBrowserClient, isSupabaseConfigured } from "@/services/supabase/client";
import { spotifyOAuthScopes } from "@/domaines/statistiques/services/spotify";
import { isEmailVerified } from "@/domaines/authentification/services/emailVerification";

export function getAuthSuccessPath(search = "") {
  const candidate = new URLSearchParams(search).get("next");
  if (!candidate?.startsWith("/spotify/onboarding?")) return "/spotify/onboarding";
  try {
    const parsed = new URL(candidate, "https://audiva.invalid");
    if (parsed.origin !== "https://audiva.invalid" || parsed.pathname !== "/spotify/onboarding") return "/spotify/onboarding";
    const destination = parsed.searchParams.get("next");
    if (!destination?.startsWith("/") || destination.startsWith("//") || destination.startsWith("/spotify/onboarding")) return "/spotify/onboarding";
    return `/spotify/onboarding?next=${encodeURIComponent(destination)}`;
  } catch { return "/spotify/onboarding"; }
}

function client() {
  if (!isSupabaseConfigured) throw new Error("Ajoutez NEXT_PUBLIC_SUPABASE_URL et NEXT_PUBLIC_SUPABASE_ANON_KEY dans .env, puis redémarrez Audiva.");
  return getSupabaseBrowserClient();
}

function configuredSiteOrigin() {
  const configured = process.env.NEXT_PUBLIC_SITE_URL || (window.location.hostname.endsWith(".vercel.app") ? "https://audiva-tau.vercel.app" : "");
  if (!configured) return "";
  try {
    const url = new URL(configured);
    if (url.protocol === "https:" || ["localhost", "127.0.0.1"].includes(url.hostname)) return url.origin;
  } catch { /* Ignore malformed public configuration and stay on the current origin. */ }
  return "";
}

function isLoopbackHost(hostname = window.location.hostname) {
  return ["localhost", "127.0.0.1"].includes(hostname);
}

/**
 * PKCE verifier cookies are scoped to the origin that starts OAuth. If a Vercel
 * preview is protected, move the browser to the public site BEFORE starting the
 * flow; sending only the callback to another host loses the verifier/session.
 */
export function moveAuthFlowToCanonicalSite() {
  const current = new URL(window.location.href);
  const canonical = configuredSiteOrigin();
  if (isLoopbackHost(current.hostname) || !current.hostname.endsWith(".vercel.app") || !canonical || current.origin === canonical) return false;
  const destination = new URL(`${current.pathname}${current.search}${current.hash}`, canonical);
  destination.searchParams.set("theme", document.documentElement.dataset.theme === "apple" ? "apple" : "audiva");
  window.location.replace(destination.href);
  return true;
}

function authCallbackOrigin() {
  if (isLoopbackHost()) return window.location.origin;
  // OAuth callbacks must use the same origin that created the PKCE verifier.
  return window.location.origin;
}

function authEmailRedirectOrigin() {
  if (isLoopbackHost()) return window.location.origin;
  return configuredSiteOrigin() || window.location.origin;
}

export async function loginWithEmail(email, password) {
  const { data, error } = await client().auth.signInWithPassword({ email: email.trim(), password });
  if (error) throw error;
  if (!isEmailVerified(data.user)) {
    await client().auth.signOut({ scope: "local" });
    throw new Error("Confirmez votre adresse e-mail avec le code OTP avant de vous connecter.");
  }
  return data;
}

export async function registerWithEmail({ email, password, displayName, redirectPath = "/spotify/onboarding" }) {
  const safeRedirectPath = redirectPath.startsWith("/") && !redirectPath.startsWith("//") ? redirectPath : "/spotify/onboarding";
  const callback = new URL("/auth/callback", authEmailRedirectOrigin());
  callback.searchParams.set("next", safeRedirectPath);
  const { data, error } = await client().auth.signUp({
    email: email.trim(), password,
    options: { emailRedirectTo: callback.toString(), data: { display_name: displayName.trim() } },
  });
  if (error) throw error;
  if (data.session && !isEmailVerified(data.user)) {
    await client().auth.signOut({ scope: "local" });
    return { ...data, session: null };
  }
  return data;
}

export async function verifySignupOtp(email, token) {
  const { data, error } = await client().auth.verifyOtp({ email: email.trim(), token: token.trim(), type: "signup" });
  if (error) throw error;
  if (!data.session || !isEmailVerified(data.user)) {
    await client().auth.signOut({ scope: "local" });
    throw new Error("Le code n’a pas confirmé votre adresse. Vérifiez le code reçu puis réessayez.");
  }
  return data;
}

export async function resendSignupOtp(email) {
  const { error } = await client().auth.resend({ email: email.trim(), type: "signup" });
  if (error) throw error;
}

export async function signInWithGoogle(redirectPath = "/spotify/onboarding") {
  if (moveAuthFlowToCanonicalSite()) return null;
  const callback = new URL("/auth/callback", authCallbackOrigin());
  callback.searchParams.set("next", redirectPath.startsWith("/") && !redirectPath.startsWith("//") ? redirectPath : "/spotify/onboarding");
  callback.searchParams.set("theme", document.documentElement.dataset.theme === "apple" ? "apple" : "audiva");
  const { data, error } = await client().auth.signInWithOAuth({
    provider: "google",
    options: { redirectTo: callback.toString(), skipBrowserRedirect: true },
  });
  if (error) throw error;
  if (!data?.url) throw new Error("Google n’a pas fourni d’adresse de connexion.");
  window.location.assign(data.url);
  return data;
}

export async function signInWithSpotify(redirectPath = "/spotify/onboarding") {
  if (moveAuthFlowToCanonicalSite()) return null;
  const safePath = redirectPath.startsWith("/") && !redirectPath.startsWith("//") ? redirectPath : "/spotify/onboarding";
  const callback = new URL("/auth/callback", authCallbackOrigin());
  callback.searchParams.set("next", safePath);
  const { data, error } = await client().auth.signInWithOAuth({
    provider: "spotify",
    options: { redirectTo: callback.toString(), scopes: spotifyOAuthScopes },
  });
  if (error) throw error;
  return data;
}

export async function requestPasswordReset(email) {
  const callback = new URL("/auth/callback", authEmailRedirectOrigin());
  callback.searchParams.set("next", "/authentification/reinitialiser");
  const { error } = await client().auth.resetPasswordForEmail(email.trim(), {
    redirectTo: callback.toString(),
  });
  if (error) throw error;
}

export async function updatePassword(password) {
  const { data, error } = await client().auth.updateUser({ password });
  if (error) throw error;
  return data;
}

export async function updateEmail(email) {
  const { data, error } = await client().auth.updateUser({ email: email.trim() });
  if (error) throw error;
  return data;
}

export async function signOut() {
  const { error } = await client().auth.signOut();
  if (error) throw error;
}
