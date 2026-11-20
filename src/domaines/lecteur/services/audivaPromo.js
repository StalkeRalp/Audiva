const ENABLED_KEY = "audiva-promo-enabled";
const COUNT_KEY = "audiva-promo-song-count";
const WELCOME_KEY = "audiva-promo-welcome-user";

export function promoEnabled() {
  try { return localStorage.getItem(ENABLED_KEY) !== "false"; } catch { return true; }
}

export function setPromoEnabled(enabled) {
  try { localStorage.setItem(ENABLED_KEY, enabled ? "true" : "false"); } catch {}
  if (typeof window !== "undefined") window.dispatchEvent(new Event("audiva-promo-settings-changed"));
}

export function claimWelcomePromo(userId) {
  if (!userId || !promoEnabled()) return false;
  try {
    if (localStorage.getItem(WELCOME_KEY) === userId) return false;
    localStorage.setItem(WELCOME_KEY, userId);
    return true;
  } catch { return false; }
}

export function countPromoSong() {
  if (!promoEnabled()) return false;
  try {
    const count = (Number(localStorage.getItem(COUNT_KEY)) || 0) + 1;
    if (count >= 7) { localStorage.setItem(COUNT_KEY, "0"); return true; }
    localStorage.setItem(COUNT_KEY, String(count));
  } catch {}
  return false;
}
