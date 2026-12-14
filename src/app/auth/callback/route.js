import { NextResponse } from "next/server";
import { createServerClient } from "@supabase/ssr";
import { safeLocalRedirect } from "@/domaines/authentification/utilitaires/authRedirects.mjs";

export async function GET(request) {
  const url = new URL(request.url);
  const code = url.searchParams.get("code");
  const flowId = url.searchParams.get("sb_flow_id");
  const next = safeLocalRedirect(url.searchParams.get("next"), "/accueil", { rejectAuthCallback: true });
  const requestedTheme = url.searchParams.get("theme");
  const providerError = url.searchParams.get("error_code") || url.searchParams.get("error");
  const supabaseUrl = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const supabaseKey = process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY || process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY;
  const authCookies = [];
  const redirect = (destination) => {
    const response = NextResponse.redirect(new URL(destination, url.origin));
    response.headers.set("Cache-Control", "no-store, max-age=0");
    for (const cookie of authCookies) response.cookies.set(cookie.name, cookie.value, cookie.options);
    if (requestedTheme === "apple" || requestedTheme === "audiva") {
      response.cookies.set("audiva-color-theme", requestedTheme, { path: "/", maxAge: 60 * 60 * 24 * 365, sameSite: "lax", httpOnly: false, secure: url.protocol === "https:" });
    }
    return response;
  };
  if (providerError) {
    if (providerError === "access_denied") return redirect("/authentification/connexion?erreur=annulee");
    if (providerError === "unexpected_failure" || /server_error/i.test(providerError)) {
      return redirect("/authentification/connexion?erreur=service");
    }
    return redirect("/authentification/connexion?erreur=confirmation");
  }
  if (!supabaseUrl || !supabaseKey) return redirect("/authentification/connexion?erreur=configuration");
  const supabase = createServerClient(supabaseUrl, supabaseKey, {
    auth: { experimental: { appendPkceFlowIdToRedirects: true } },
    cookies: {
      getAll: () => request.cookies.getAll(),
      setAll: (cookies) => authCookies.push(...cookies),
    },
  });
  if (code) {
    try {
      const { error } = await supabase.auth.exchangeCodeForSession(code, flowId ? { flowId } : undefined);
      if (!error) return redirect(next);
      console.warn("[auth/callback] Supabase session exchange failed:", error.code || error.name || "unknown_error", error.status ?? "no_status");
      if (error.status === 401 || error.status === 403 || error.code === "bad_jwt") return redirect("/authentification/connexion?erreur=configuration");
      if (error.name === "AuthRetryableFetchError" || error.status === 0) return redirect("/authentification/connexion?erreur=reseau");
      if (error.status >= 500 || error.code === "unexpected_failure") return redirect("/authentification/connexion?erreur=service");
    } catch (error) {
      console.warn("[auth/callback] Supabase session exchange threw:", error.code || error.name || "unknown_error");
      if (error.name === "AuthRetryableFetchError" || error.status === 0 || /fetch failed|network/i.test(error.message || "")) {
        return redirect("/authentification/connexion?erreur=reseau");
      }
      if (error.status >= 500 || error.code === "unexpected_failure") return redirect("/authentification/connexion?erreur=service");
    }
  }
  return redirect("/authentification/connexion?erreur=confirmation");
}
