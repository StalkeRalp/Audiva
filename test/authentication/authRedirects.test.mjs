import test from "node:test";
import assert from "node:assert/strict";
import {
  AUTH_HOME_PATH,
  VERCEL_PRODUCTION_ORIGIN,
  isValidSpotifyOAuthResponse,
  resolveAuthOrigin,
  safeLocalRedirect,
  shouldForwardRootAuthCode,
} from "../../src/domaines/authentification/utilitaires/authRedirects.mjs";

test("the configured post-authentication target is the home flow", () => {
  assert.equal(AUTH_HOME_PATH, "/spotify/onboarding?next=%2Faccueil");
  assert.equal(safeLocalRedirect("/spotify/onboarding?next=%2Faccueil", "/accueil"), AUTH_HOME_PATH);
});

test("callback destinations are local, preserve safe query/hash, and reject open redirects", () => {
  assert.equal(safeLocalRedirect("/accueil?theme=apple#today"), "/accueil?theme=apple#today");
  for (const input of ["https://attacker.example", "//attacker.example", "/\\\\attacker.example", "/%2f%2fattacker.example", "/%5c%5cattacker.example", "/%0d%0aLocation:evil"]) {
    assert.equal(safeLocalRedirect(input, "/accueil"), "/accueil", input);
  }
  assert.equal(safeLocalRedirect("/auth/callback", "/accueil", { rejectAuthCallback: true }), "/accueil");
});

test("local OAuth never moves between localhost and 127.0.0.1 or to production", () => {
  assert.equal(resolveAuthOrigin({ hostname: "localhost", origin: "http://localhost:3001", siteUrl: VERCEL_PRODUCTION_ORIGIN }), "http://localhost:3001");
  assert.equal(resolveAuthOrigin({ hostname: "127.0.0.1", origin: "http://127.0.0.1:3001", siteUrl: VERCEL_PRODUCTION_ORIGIN }), "http://127.0.0.1:3001");
});

test("Vercel preview OAuth uses a stable configured production origin", () => {
  const preview = "https://audiva-branch-123.vercel.app";
  assert.equal(resolveAuthOrigin({ hostname: "audiva-branch-123.vercel.app", origin: preview, siteUrl: preview }), VERCEL_PRODUCTION_ORIGIN);
  assert.equal(resolveAuthOrigin({ hostname: "audiva-branch-123.vercel.app", origin: preview, siteUrl: VERCEL_PRODUCTION_ORIGIN }), VERCEL_PRODUCTION_ORIGIN);
  assert.equal(resolveAuthOrigin({ hostname: "audiva-tau.vercel.app", origin: VERCEL_PRODUCTION_ORIGIN }), VERCEL_PRODUCTION_ORIGIN);
});

test("a configured custom production origin is accepted only over HTTPS", () => {
  assert.equal(resolveAuthOrigin({ hostname: "audiva.example", origin: "https://audiva.example", siteUrl: "https://audiva.example" }), "https://audiva.example");
  assert.equal(resolveAuthOrigin({ hostname: "audiva.example", origin: "https://audiva.example", siteUrl: "http://attacker.example" }), "https://audiva.example");
});

test("only root OAuth codes are forwarded to the server callback", () => {
  assert.equal(shouldForwardRootAuthCode("/", new URLSearchParams("code=abc")), true);
  assert.equal(shouldForwardRootAuthCode("/", new URLSearchParams("error=access_denied")), false);
  assert.equal(shouldForwardRootAuthCode("/accueil", new URLSearchParams("code=abc")), false);
});

test("Spotify PKCE callback rejects denial, missing code, and mismatched state", () => {
  assert.equal(isValidSpotifyOAuthResponse({ expectedState: "s1", responseState: "s1", code: "c1" }), true);
  assert.equal(isValidSpotifyOAuthResponse({ expectedState: "s1", responseState: "s2", code: "c1" }), false);
  assert.equal(isValidSpotifyOAuthResponse({ expectedState: "s1", responseState: "s1", code: "", denied: false }), false);
  assert.equal(isValidSpotifyOAuthResponse({ expectedState: "s1", responseState: "s1", code: "c1", denied: true }), false);
});
