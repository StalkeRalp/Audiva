export const AUTH_HOME_PATH = "/spotify/onboarding?next=%2Faccueil";
export const VERCEL_PRODUCTION_ORIGIN = "https://audiva-tau.vercel.app";
const INTERNAL_ORIGIN = "https://audiva.invalid";

export function isLoopbackHostname(hostname = "") {
  return hostname === "localhost" || hostname === "127.0.0.1" || hostname === "[::1]" || hostname === "::1";
}

export function safeLocalRedirect(value, fallback = "/accueil", { rejectAuthCallback = false } = {}) {
  if (typeof value !== "string" || !value.startsWith("/") || value.startsWith("//") || value.includes("\\") || /%2f|%5c/i.test(value.split(/[?#]/, 1)[0]) || /%0[0-9a-f]|%1[0-9a-f]|%7f/i.test(value) || /[\u0000-\u001f\u007f]/.test(value)) return fallback;
  try {
    const target = new URL(value, INTERNAL_ORIGIN);
    if (target.origin !== INTERNAL_ORIGIN || target.username || target.password) return fallback;
    if (rejectAuthCallback && target.pathname === "/auth/callback") return fallback;
    return `${target.pathname}${target.search}${target.hash}`;
  } catch {
    return fallback;
  }
}

export function shouldForwardRootAuthCode(pathname, searchParams) {
  return pathname === "/" && Boolean(searchParams?.has?.("code"));
}

export function isValidSpotifyOAuthResponse({ expectedState, responseState, code, denied = false } = {}) {
  return !denied && typeof code === "string" && code.length > 0 && typeof expectedState === "string" && expectedState.length > 0 && expectedState === responseState;
}

function parseConfiguredOrigin(siteUrl) {
  if (typeof siteUrl !== "string" || !siteUrl.trim()) return "";
  try {
    const url = new URL(siteUrl);
    const loopback = isLoopbackHostname(url.hostname);
    if (url.protocol !== "https:" && !(loopback && url.protocol === "http:")) return "";
    if (url.username || url.password || url.pathname !== "/" || url.search || url.hash) return "";
    return url.origin;
  } catch {
    return "";
  }
}

export function resolveAuthOrigin({ hostname = "", origin = "", siteUrl = "" } = {}) {
  // Browser storage and PKCE verifiers are origin-scoped; localhost must never
  // be silently moved to a different host or to the deployed application.
  if (isLoopbackHostname(hostname)) return origin;

  const configured = parseConfiguredOrigin(siteUrl);
  if (hostname.endsWith(".vercel.app")) {
    // A preview may inherit its own deployment URL as NEXT_PUBLIC_SITE_URL.
    // Prefer the stable production site in that case.
    if (configured && configured !== origin) return configured;
    return VERCEL_PRODUCTION_ORIGIN;
  }
  return configured || origin;
}
