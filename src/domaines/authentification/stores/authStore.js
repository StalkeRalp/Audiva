import { create } from "zustand";

const OFFLINE_USER_KEY = "audiva-auth-offline-user";

function safeOfflineUser(user) {
  if (!user?.id) return null;
  return {
    id: String(user.id),
    email: typeof user.email === "string" ? user.email : null,
    email_confirmed_at: user.email_confirmed_at || null,
    confirmed_at: user.confirmed_at || null,
    app_metadata: {
      provider: user.app_metadata?.provider || null,
      providers: Array.isArray(user.app_metadata?.providers) ? user.app_metadata.providers.filter(value => typeof value === "string") : [],
    },
    user_metadata: {
      display_name: user.user_metadata?.display_name || user.user_metadata?.full_name || user.user_metadata?.name || null,
      full_name: user.user_metadata?.full_name || user.user_metadata?.name || null,
      avatar_url: user.user_metadata?.avatar_url || user.user_metadata?.picture || null,
    },
  };
}

export function readOfflineAuthUser() {
  if (typeof window === "undefined") return null;
  try {
    const user = safeOfflineUser(JSON.parse(window.localStorage.getItem(OFFLINE_USER_KEY) || "null"));
    if (!user) window.localStorage.removeItem(OFFLINE_USER_KEY);
    return user;
  } catch { return null; }
}

function storeOfflineAuthUser(user) {
  if (typeof window === "undefined") return;
  try {
    if (!user) window.localStorage.removeItem(OFFLINE_USER_KEY);
    else {
      const safeUser = safeOfflineUser(user);
      if (safeUser) window.localStorage.setItem(OFFLINE_USER_KEY, JSON.stringify(safeUser));
    }
  } catch { /* Offline identity is a convenience; local music must still open if storage is unavailable. */ }
}

export function clearOfflineAuthUser() {
  storeOfflineAuthUser(null);
}

export const useAuthStore = create((set) => ({
  user: null,
  isAuthenticated: false,
  loading: true,
  status: "loading",
  setUser: (user) => { storeOfflineAuthUser(user); set({ user, isAuthenticated: Boolean(user), loading: false, status: "ready" }); },
  setSession: (user, loading = false, status = "ready") => {
    if (status === "ready" && user) storeOfflineAuthUser(user);
    set({ user, isAuthenticated: Boolean(user), loading, status });
  },
  clearUser: () => { storeOfflineAuthUser(null); set({ user: null, isAuthenticated: false, loading: false, status: "ready" }); },
}));
