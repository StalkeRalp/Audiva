import { NextResponse } from "next/server";
import { createServerClient } from "@supabase/ssr";

export async function GET(request) {
  const url = new URL(request.url);
  const code = url.searchParams.get("code");
  const flowId = url.searchParams.get("sb_flow_id");
  const requested = url.searchParams.get("next") || "/accueil";
  const next = requested.startsWith("/") && !requested.startsWith("//") ? requested : "/accueil";
  const requestedTheme = url.searchParams.get("theme");
  const supabaseUrl = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const supabaseKey = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY || process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY;
  const authCookies = [];
  const redirect = (destination) => {
    const response = NextResponse.redirect(new URL(destination, url.origin));
    for (const cookie of authCookies) response.cookies.set(cookie.name, cookie.value, cookie.options);
    if (requestedTheme === "apple" || requestedTheme === "audiva") {
      response.cookies.set("audiva-color-theme", requestedTheme, { path: "/", maxAge: 60 * 60 * 24 * 365, sameSite: "lax", httpOnly: false, secure: url.protocol === "https:" });
    }
    return response;
  };
  if (!supabaseUrl || !supabaseKey) return redirect("/authentification/connexion?erreur=configuration");
  const supabase = createServerClient(supabaseUrl, supabaseKey, {
    auth: { experimental: { appendPkceFlowIdToRedirects: true } },
    cookies: {
      getAll: () => request.cookies.getAll(),
      setAll: (cookies) => authCookies.push(...cookies),
    },
  });
  if (code) {
    const { error } = await supabase.auth.exchangeCodeForSession(code, flowId ? { flowId } : undefined);
    if (!error) return redirect(next);
    console.warn("[auth/callback] Supabase session exchange failed:", error.code || error.name || "unknown_error");
    if (error.name === "AuthRetryableFetchError" || error.status === 0) {
      return redirect("/authentification/connexion?erreur=reseau");
    }
  }
  return redirect("/authentification/connexion?erreur=confirmation");
}
