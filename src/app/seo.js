const DEFAULT_SITE_ORIGIN = "https://audiva-tau.vercel.app";

export function getSiteOrigin() {
  const configured = process.env.NEXT_PUBLIC_SITE_URL?.trim();
  const productionDomain = process.env.VERCEL_PROJECT_PRODUCTION_URL?.trim();
  const candidates = [configured, productionDomain ? `https://${productionDomain}` : null, DEFAULT_SITE_ORIGIN];

  for (const candidate of candidates) {
    if (!candidate) continue;
    try {
      const url = new URL(candidate);
      if (url.protocol === "https:" || url.protocol === "http:") return url.origin;
    } catch {
      // Ignore malformed deploy configuration and fall back to a known origin.
    }
  }

  return DEFAULT_SITE_ORIGIN;
}
