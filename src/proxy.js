import { NextResponse } from "next/server";
import { createServerClient } from "@supabase/ssr";
import { shouldForwardRootAuthCode, VERCEL_PRODUCTION_ORIGIN } from "@/domaines/authentification/utilitaires/authRedirects.mjs";

export async function proxy(request) {
  const canonicalOrigin = new URL(VERCEL_PRODUCTION_ORIGIN);
  const isVercelAlias = request.nextUrl.hostname.endsWith(".vercel.app") && request.nextUrl.origin !== canonicalOrigin.origin;
  const isAuthRoute = request.nextUrl.pathname.startsWith("/auth/")
    || request.nextUrl.pathname.startsWith("/authentification/")
    || request.nextUrl.pathname.startsWith("/spotify/");
  if (isVercelAlias && isAuthRoute) {
    const canonicalUrl = new URL(`${request.nextUrl.pathname}${request.nextUrl.search}`, canonicalOrigin);
    const response = NextResponse.redirect(canonicalUrl);
    response.headers.set("Cache-Control", "no-store, max-age=0");
    return response;
  }

  // Supabase falls back to its configured Site URL when Google rejects the
  // external authorization-code exchange. Route that root-level error to the
  // sign-in screen instead of showing the generic expired-link message.
  const providerError = request.nextUrl.searchParams.get("error_code");
  const providerDescription = request.nextUrl.searchParams.get("error_description") || "";
  if (request.nextUrl.pathname === "/" && providerError === "unexpected_failure" && /unable to exchange external code/i.test(providerDescription)) {
    const loginUrl = new URL("/authentification/connexion?erreur=google_exchange", VERCEL_PRODUCTION_ORIGIN);
    if (["apple", "audiva"].includes(request.cookies.get("audiva-color-theme")?.value)) {
      loginUrl.searchParams.set("theme", request.cookies.get("audiva-color-theme").value);
    }
    const response = NextResponse.redirect(loginUrl);
    response.headers.set("Cache-Control", "no-store, max-age=0");
    return response;
  }

  // Supabase can fall back to its Site URL when a callback URL is missing
  // from the dashboard allow-list. If that URL is the site root, forward the
  // authorization code to our server callback before rendering the landing page.
  if (shouldForwardRootAuthCode(request.nextUrl.pathname, request.nextUrl.searchParams)) {
    const callbackUrl = request.nextUrl.clone();
    callbackUrl.pathname = "/auth/callback";
    const response = NextResponse.redirect(callbackUrl);
    response.headers.set("Cache-Control", "no-store, max-age=0");
    return response;
  }

  const supabaseUrl = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const supabaseKey = process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY || process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY;
  const connectivity = request.cookies.get("audiva-connectivity")?.value;
  const hasSessionCookie = request.cookies.getAll().some(cookie => cookie.name.startsWith("sb-") && cookie.name.includes("-auth-token"));
  let response = NextResponse.next({ request });
  // This client-side hint avoids contacting Supabase during local/offline app
  // navigation. A missing hint is treated as offline until OfflineSupport runs.
  if (!supabaseUrl || !supabaseKey || connectivity !== "online" || !hasSessionCookie) return response;

  const supabase = createServerClient(supabaseUrl, supabaseKey, {
    auth: { experimental: { appendPkceFlowIdToRedirects: true } },
    cookies: {
      getAll: () => request.cookies.getAll(),
      setAll(cookiesToSet) {
        for (const { name, value } of cookiesToSet) request.cookies.set(name, value);
        response = NextResponse.next({ request });
        for (const { name, value, options } of cookiesToSet) response.cookies.set(name, value, options);
      },
    },
  });

  // Refresh and validate the cookie session without forcing a network login
  // redirect. Keep the local UI available if Auth is temporarily unreachable;
  // Postgres RLS still rejects expired/invalid bearer tokens.
  try { await supabase.auth.getClaims(); } catch { /* Offline or transient Auth error: preserve the existing cookies. */ }
  return response;
}

export const config = { matcher: ["/((?!_next/static|_next/image|favicon.ico|.*\\.(?:svg|png|jpg|jpeg|gif|webp)$).*)"] };
