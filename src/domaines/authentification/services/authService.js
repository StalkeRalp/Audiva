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

function authCallbackOrigin() {
  const current = window.location.origin;
  const isLoopback = ["localhost", "127.0.0.1"].includes(window.location.hostname);
  if (isLoopback) return current;
  const configured = process.env.NEXT_PUBLIC_SITE_URL || (window.location.hostname.endsWith(".vercel.app") ? "https://audiva-tau.vercel.app" : "");
  if (!configured) return current;
  try {
    const canonical = new URL(configured);
    if (canonical.protocol === "https:") return canonical.origin;
  } catch { /* Fall back to the current origin when the public URL is unset or malformed. */ }
  return current;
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
  const { data, error } = await client().auth.signUp({
    email: email.trim(), password,
    options: { emailRedirectTo: `${window.location.origin}/auth/callback?next=${encodeURIComponent(redirectPath)}`, data: { display_name: displayName.trim() } },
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
  const callback = new URL("/auth/callback", authCallbackOrigin());
  callback.searchParams.set("next", redirectPath);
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
  const safePath = redirectPath.startsWith("/") && !redirectPath.startsWith("//") ? redirectPath : "/spotify/onboarding";
  const { data, error } = await client().auth.signInWithOAuth({
    provider: "spotify",
    options: { redirectTo: `${window.location.origin}/auth/callback?next=${encodeURIComponent(safePath)}`, scopes: spotifyOAuthScopes },
  });
  if (error) throw error;
  return data;
}

export async function requestPasswordReset(email) {
  const { error } = await client().auth.resetPasswordForEmail(email.trim(), {
    redirectTo: `${window.location.origin}/auth/callback?next=/authentification/reinitialiser`,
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
