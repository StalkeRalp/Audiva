"use client";

import { useEffect } from "react";
import { isSupabaseConfigured, getSupabaseBrowserClient } from "@/services/supabase/client";
import { clearOfflineAuthUser, readOfflineAuthUser, useAuthStore } from "@/domaines/authentification/stores/authStore";
import { useSocialStore } from "@/domaines/social/stores/socialStore";
import { subscribeSocial } from "@/domaines/social/services/supabaseSocial";
import { restoreCloudPersonalData, syncPersonalData } from "@/services/supabase/personalData";
import { useBibliothequeStore } from "@/domaines/bibliotheque/stores/bibliothequeStore";
import { usePlaylistsStore } from "@/domaines/playlists/stores/playlistsStore";
import { useLecteurStore } from "@/domaines/lecteur/stores/lecteurStore";
import { useIntelligenceStore } from "@/domaines/statistiques/stores/intelligenceStore";
import { storeSpotifyProviderSession } from "@/domaines/statistiques/services/spotify";
import { isEmailVerified } from "@/domaines/authentification/services/emailVerification";

function sessionUser(session) {
  return isEmailVerified(session?.user) ? session.user : null;
}

function discardUnverifiedSession(client, session) {
  if (session?.user && !isEmailVerified(session.user)) return true;
  return false;
}

export default function AuthProvider({ children }) {
  const setSession = useAuthStore(state => state.setSession);
  const user = useAuthStore(state => state.user);
  const hydrateSocial = useSocialStore(state => state.hydrateCloud);
  useEffect(() => {
    if (!isSupabaseConfigured) { setSession(null, false, "missing-config"); return; }
    let active = true, receivedAuthEvent = false, sessionCheck = null, clearingUnverifiedSession = false;
    let lastSessionCheck = 0;
    let client = null;
    let subscription = null;

    const goOffline = () => {
      client?.auth.stopAutoRefresh();
      const currentUser = useAuthStore.getState().user || readOfflineAuthUser();
      setSession(currentUser, false, "offline");
    };

    const refreshSession = async (force = false) => {
      if (!active || !navigator.onLine || !client) return;
      if (sessionCheck) return sessionCheck;
      const now = Date.now();
      if (!force && now - lastSessionCheck < 1500) return;
      lastSessionCheck = now;
      sessionCheck = (async () => {
        try {
          const { data, error } = await client.auth.getSession();
          if (!active) return;
          if (error) { goOffline(); return; }
          const unverified = discardUnverifiedSession(client, data.session);
          if (unverified) {
            // Stop the timer before clearing an unverified local session so it cannot
            // race an SDK refresh that is already in progress.
            client.auth.stopAutoRefresh();
            setSession(null, false, "ready");
            if (!clearingUnverifiedSession) {
              clearingUnverifiedSession = true;
              try { await client.auth.signOut({ scope: "local" }); }
              catch (signOutError) {
                if (signOutError?.name !== "AuthRefreshDiscardedError") throw signOutError;
              } finally { clearingUnverifiedSession = false; }
            }
            return;
          }
          setSession(sessionUser(data.session), false, "ready");
          client.auth.startAutoRefresh();
        } catch {
          if (active) goOffline();
        } finally { sessionCheck = null; }
      })();
      return sessionCheck;
    };

    const startAuth = async () => {
      if (!active) return;
      if (!navigator.onLine) { goOffline(); return; }
      try {
        client ||= getSupabaseBrowserClient();
        if (!subscription) {
          const { data: { subscription: authSubscription } } = client.auth.onAuthStateChange((event, session) => {
            receivedAuthEvent = true;
            storeSpotifyProviderSession(session, event);
            const verifiedUser = sessionUser(session);
            if (event === "SIGNED_OUT") clearOfflineAuthUser();
            if (event === "INITIAL_SESSION" && !session && useAuthStore.getState().status === "offline" && readOfflineAuthUser()) {
              setSession(readOfflineAuthUser(), false, "offline");
              return;
            }
            if (verifiedUser) { try { window.localStorage.removeItem("audiva-explicitly-signed-out"); } catch {} }
            discardUnverifiedSession(client, session);
            setSession(verifiedUser, false, "ready");
          });
          subscription = authSubscription;
        }
        if (sessionCheck) await sessionCheck;
        if (!active) return;
        sessionCheck = client.auth.getSession();
        const { data, error } = await sessionCheck;
        sessionCheck = null;
        if (!active) return;
        if (error) { goOffline(); return; }
        const verifiedUser = sessionUser(data.session);
        if (discardUnverifiedSession(client, data.session)) {
          client.auth.stopAutoRefresh();
          setSession(null, false, "ready");
          if (!clearingUnverifiedSession) {
            clearingUnverifiedSession = true;
            try { await client.auth.signOut({ scope: "local" }); }
            catch (signOutError) { if (signOutError?.name !== "AuthRefreshDiscardedError") throw signOutError; }
            finally { clearingUnverifiedSession = false; }
          }
          return;
        }
        if (!data.session && useAuthStore.getState().status === "offline" && readOfflineAuthUser()) {
          setSession(readOfflineAuthUser(), false, "offline");
        } else if (!data.session) {
          clearOfflineAuthUser();
          setSession(null, false, "ready");
        } else if (!receivedAuthEvent) {
          setSession(verifiedUser, false, "ready");
        }
        if (navigator.onLine) client.auth.startAutoRefresh();
      } catch {
        if (active) goOffline();
      }
    };

    const stopRefreshOffline = () => goOffline();
    const resumeRefreshOnline = () => { if (client) refreshSession(true); else startAuth(); };
    if (navigator.onLine) startAuth();
    else goOffline();
    window.addEventListener("offline", stopRefreshOffline);
    window.addEventListener("online", resumeRefreshOnline);
    const onTabVisible = () => {
      if (document.visibilityState !== "visible") return;
      if (useAuthStore.getState().status === "offline") startAuth();
      else refreshSession();
    };
    window.addEventListener("focus", onTabVisible);
    document.addEventListener("visibilitychange", onTabVisible);
    return () => { active = false; client?.auth.stopAutoRefresh(); subscription?.unsubscribe(); window.removeEventListener("offline", stopRefreshOffline); window.removeEventListener("online", resumeRefreshOnline); window.removeEventListener("focus", onTabVisible); document.removeEventListener("visibilitychange", onTabVisible); };
  }, [setSession]);
  useEffect(() => {
    if (!user?.id || !isSupabaseConfigured) {
      const social = useSocialStore.getState();
      if (social.activeUserId !== null || social.friends.length || social.requests.length || social.sentRequests.length || social.conversations.length || social.notifications.length || social.activities.length || social.cloudLoading) {
        useSocialStore.setState({ friends: [], requests: [], sentRequests: [], conversations: [], notifications: [], activities: [], loadingConversationIds: [], loadedConversationIds: [], activeUserId: null, cloudLoading: false });
      }
      return;
    }
    let channel = null, refreshTimer = null;
    const refreshSocial = event => {
      if (event?.table === "audiva_messages" && (event.new?.sender_id || event.old?.sender_id) === user.id) return;
      window.clearTimeout(refreshTimer);
      refreshTimer = window.setTimeout(() => hydrateSocial(user.id, { force: true }), 450);
    };
    const connect = () => {
      if (!navigator.onLine || channel) return;
      hydrateSocial(user.id);
      channel = subscribeSocial(user.id, refreshSocial);
    };
    const disconnect = () => {
      if (!channel) return;
      window.clearTimeout(refreshTimer);
      getSupabaseBrowserClient().removeChannel(channel);
      channel = null;
    };
    connect();
    window.addEventListener("online", connect);
    window.addEventListener("offline", disconnect);
    return () => { window.clearTimeout(refreshTimer); disconnect(); window.removeEventListener("online", connect); window.removeEventListener("offline", disconnect); };
  }, [user?.id, hydrateSocial]);
  useEffect(() => {
    if (!user?.id || !isSupabaseConfigured) return;
    let active = true, timer = null, running = false, rerun = false, ready = false;
    const sync = async () => {
      if (!ready || !navigator.onLine) return;
      if (running) { rerun = true; return; }
      running = true;
      try {
        await syncPersonalData(user.id);
        if (active) window.dispatchEvent(new CustomEvent("audiva-cloud-sync", { detail: { status: "done" } }));
      } catch (error) {
        if (navigator.onLine) console.warn("Audiva cloud sync:", error.message);
        if (active && navigator.onLine) window.dispatchEvent(new CustomEvent("audiva-cloud-sync", { detail: { status: "error", message: error.message } }));
      }
      running = false;
      if (rerun && active) { rerun = false; schedule(); }
    };
    const schedule = () => { if (!ready) return; window.clearTimeout(timer); timer = window.setTimeout(sync, 1400); };
    const restore = async () => {
      if (!navigator.onLine) { ready = true; return; }
      try {
        const cloud = await restoreCloudPersonalData(user.id);
        if (!active) return;
        if (cloud.favorites.length) {
          const current = useLecteurStore.getState();
          const merged = [...new Map([...cloud.favorites, ...current.likedTracks].map(track => [track.id, track])).values()];
          useLecteurStore.setState({ likedTracks: merged, likedTrackIds: [...new Set([...current.likedTrackIds, ...merged.map(track => track.id)])] });
        }
        if (cloud.playlists.length) {
          const current = usePlaylistsStore.getState();
          const merged = [...new Map([...current.playlists, ...cloud.playlists].map(item => [item.id, item])).values()];
          current.setPlaylists(merged);
        }
        if (cloud.plays.length) {
          const current = useIntelligenceStore.getState();
          useIntelligenceStore.setState({ plays: [...new Map([...cloud.plays, ...current.plays].map(play => [play.id, play])).values()] });
        }
        ready = true;
        schedule();
      } catch (error) { if (navigator.onLine) console.warn("Audiva cloud restore:", error.message); ready = true; }
    };
    const unsubscribers = [
      useBibliothequeStore.subscribe((state, previous) => { if (state.tracks !== previous.tracks) schedule(); }),
      usePlaylistsStore.subscribe((state, previous) => { if (state.playlists !== previous.playlists || state.favoritePlaylists !== previous.favoritePlaylists) schedule(); }),
      useLecteurStore.subscribe((state, previous) => { if (state.likedTracks !== previous.likedTracks || state.recentTracks !== previous.recentTracks) schedule(); }),
      useIntelligenceStore.subscribe((state, previous) => { if (state.plays !== previous.plays) schedule(); }),
    ];
    const onManualSync = () => schedule();
    const onOnline = () => { restore(); };
    const onOffline = () => { window.clearTimeout(timer); };
    window.addEventListener("audiva-sync-requested", onManualSync);
    window.addEventListener("online", onOnline);
    window.addEventListener("offline", onOffline);
    restore();
    return () => { active = false; window.clearTimeout(timer); unsubscribers.forEach(unsubscribe => unsubscribe()); window.removeEventListener("audiva-sync-requested", onManualSync); window.removeEventListener("online", onOnline); window.removeEventListener("offline", onOffline); };
  }, [user?.id]);
  return children;
}
