"use client";

import { LyricsPanel } from "@/domaines/lecteur/composants/LyricsPanel";
import { prefetchLyrics } from "@/domaines/lecteur/services/lyricService";
import { useEcouteStore } from "@/domaines/statistiques/stores/ecouteStore";
import { useIntelligenceStore } from "@/domaines/statistiques/stores/intelligenceStore";
import Link from "next/link";
import Image from "next/image";
import { PochetteImage } from "@/composants/ui/PochetteImage";
import { getTrackCover } from "@/utilitaires/getTrackCover";
import { usePathname, useRouter } from "next/navigation";
import { useCallback, useEffect, useMemo, useRef, useState, useSyncExternalStore } from "react";
import { createPortal } from "react-dom";
import Script from "next/script";
import { HugeiconsIcon } from "@hugeicons/react";
import { Add01Icon, Album01Icon, ArrowDown01Icon, ArrowLeft01Icon, ArrowRight01Icon, ArrowUp01Icon, BluetoothIcon, BluetoothNotConnectedIcon, Cancel01Icon, CastIcon, DeviceAccessIcon, FavouriteIcon, Mic01Icon, NextIcon, PauseIcon, PictureInPicture01Icon, PlayIcon, PreviousIcon, Queue01Icon, RepeatIcon, ShuffleIcon, Share01Icon, UserIcon, VolumeHighIcon, VolumeLowIcon, VolumeMute01Icon, MoreHorizontalIcon, Clock01Icon } from "@hugeicons/core-free-icons";
import { flushPlayerStorage, isLocalTrack, useLecteurControlsStore, useLecteurStore } from "@/domaines/lecteur/stores/lecteurStore";
import { clearSpotifyPlayback, flushQueuedSpotifySeek, getSpotifyPlayback, getSpotifyRemoteDeviceId, noteSpotifyPlaybackState, registerSpotifyPlayback, setSpotifyRemoteDevice, setSpotifyRemoteVolume, updateSpotifyPlaybackDevice } from "@/domaines/lecteur/services/spotifyPlayback";
import { connectSpotify, getSpotifyAccessToken, hasSpotifySession, isSpotifyNetworkError, searchSpotify, spotifyHasStreamingScope, spotifyItem, spotifyRequest } from "@/domaines/statistiques/services/spotify";
import { useUiStore } from "@/stores/uiStore";
import { acceptTrackDrag, takeTrackDrop } from "@/utilitaires/trackDrag";
import { ElasticSlider } from "@/composants/ui/ElasticSlider";
import { analyzeLocalTrack, buildTransitionPlan } from "@/domaines/lecteur/services/autoMixEngine";
import { normalizeText } from "@/services/catalogue/normalisation";
import SpotifyDevicePicker from "@/domaines/lecteur/composants/SpotifyDevicePicker";
import { claimWelcomePromo, countPromoSong, promoEnabled, updatePromoPlayback } from "@/domaines/lecteur/services/audivaPromo";
import { useAuthStore } from "@/domaines/authentification/stores/authStore";

const bluetoothOutputPattern = /bluetooth|headphone|headset|airpod|wireless|écouteur|sony|jbl|bose|beats|soundcore|anker|marshall|wf-|wh-|buds/i;
const subscribeToNothing = () => () => {};
const getClientReadySnapshot = () => true;
const getServerReadySnapshot = () => false;

function createBoundedTransitionPlan(currentFacts, nextFacts, settings, mediaDuration, fixedTailSeconds = 0) {
  const plan = buildTransitionPlan(currentFacts, nextFacts, settings);
  const duration = Number(mediaDuration) || Number(currentFacts?.duration) || plan.duration;
  const safeDuration = Math.max(0, Math.min(fixedTailSeconds || plan.duration, duration));
  const latestStart = Math.max(0, duration - safeDuration);
  return { ...plan, duration: safeDuration, startAt: fixedTailSeconds ? latestStart : Math.min(plan.startAt, latestStart) };
}

function spotifyTrackReachedEnd(clock, store, margin = 2) {
  const trackId = store.currentTrack?.providerId;
  if (!trackId || clock?.trackId !== trackId) return false;
  const duration = Number(clock.duration) || Number(store.duration) || Number(store.currentTrack.duration) || 0;
  const position = Math.max(Number(clock.position) || 0, Number(store.currentTime) || 0);
  return duration > 0 && position >= duration - margin;
}

function sameMediaSource(actual, expected) {
  if (!actual || !expected) return false;
  try { return new URL(actual, document.baseURI).href === new URL(expected, document.baseURI).href; }
  catch { return actual === expected; }
}

export function LecteurPersistant() {
  const clientReady = useSyncExternalStore(subscribeToNothing, getClientReadySnapshot, getServerReadySnapshot);
  const pathname = usePathname();
  const router = useRouter();
  const audioRef = useRef(null);
  const promoAudioRef = useRef(null);
  const promoContinuationRef = useRef(null);
  const promoPendingRef = useRef(false);
  const transitionAudioRef = useRef(null);
  const transitionPlanRef = useRef(null);
  const transitionFrameRef = useRef(0);
  const autoMixTimerRef = useRef(0);
  const transitionStartedRef = useRef(false);
  const transitionHandoffRef = useRef(null);
  const manualMixRuntimeRef = useRef(null);
  const spotifyPlayerRef = useRef(null);
  const spotifyPlayCommandRef = useRef(null);
  const spotifyEndedTrackRef = useRef(null);
  const spotifyEndProbeRef = useRef({ trackId: null, checkedAt: 0 });
  const remoteVolumeTimerRef = useRef(0);
  const locallyEndedTrackRef = useRef(null);
  const castContextRef = useRef(null);
  const castListenersRef = useRef(null);
  const [outputName, setOutputName] = useState("");
  const [outputError, setOutputError] = useState("");
  const [castAvailable, setCastAvailable] = useState(false);
  const [castState, setCastState] = useState("disconnected");
  const [castSdkReady, setCastSdkReady] = useState(false);
  const [videoRect,setVideoRect]=useState(null);
  const [spotifySdkEnabled, setSpotifySdkEnabled] = useState(false);
  const [spotifyDeviceId, setSpotifyDeviceId] = useState(null);
  const [spotifyReady, setSpotifyReady] = useState(false);
  const [spotifyNeedsConnection, setSpotifyNeedsConnection] = useState(false);
  const [spotifyDevicesOpen, setSpotifyDevicesOpen] = useState(false);
  const [spotifyDevicesAnchor, setSpotifyDevicesAnchor] = useState(null);
  const [remoteSpotifyDeviceId, setRemoteSpotifyDeviceId] = useState(null);
  const [queueTab, setQueueTab] = useState("queue");
  const [queueNotice, setQueueNotice] = useState("");
  const [promoPlaying, setPromoPlaying] = useState(false);
  const [promoTime, setPromoTime] = useState(0);
  const [promoDuration, setPromoDuration] = useState(0);
  const [pipWindow, setPipWindow] = useState(null);
  const userId = useAuthStore(state => state.user?.id);
  const listened = useRef({ position: 0, wall: 0, id: null });
  const spotifyClock = useRef({ position: 0, wall: 0, duration: 0, trackId: null, playing: false, lastUiUpdate: 0 });
  const cancelAutoMix = useCallback(({ stopSecondary = true } = {}) => {
    if (autoMixTimerRef.current) window.clearTimeout(autoMixTimerRef.current);
    autoMixTimerRef.current = 0;
    if (transitionFrameRef.current) cancelAnimationFrame(transitionFrameRef.current);
    transitionFrameRef.current = 0;
    transitionStartedRef.current = false;
    transitionPlanRef.current = null;
    const secondary = transitionAudioRef.current;
    if (stopSecondary && secondary) { secondary.pause(); secondary.removeAttribute("src"); secondary.load(); transitionAudioRef.current = null; }
    const primary = audioRef.current;
    if (primary && isLocalTrack(useLecteurStore.getState().currentTrack)) primary.volume = useLecteurStore.getState().isMuted ? 0 : useLecteurStore.getState().volume;
  }, []);
  const startAutoMix = useCallback(async (plan, nextTrack, secondary) => {
    if (transitionStartedRef.current || !secondary || !plan || !nextTrack?.streamUrl) return;
    if (autoMixTimerRef.current) window.clearTimeout(autoMixTimerRef.current);
    autoMixTimerRef.current = 0;
    const primary = audioRef.current;
    const store = useLecteurStore.getState();
    if (!primary || primary.paused || store.currentTrack?.provider !== "local" && !isLocalTrack(store.currentTrack)) return;
    transitionStartedRef.current = true;
    try {
      secondary.playbackRate = plan.nextPlaybackRate || 1;
      secondary.currentTime = Math.min(plan.nextStartAt || 0, Number.isFinite(secondary.duration) ? secondary.duration : Infinity);
      const muted = store.isMuted;
      const base = muted ? 0 : store.volume;
      secondary.volume = Math.min(1, base * 0.001);
      await secondary.play();
      let startedAt = null;
      const durationMs = plan.duration * 1000;
      const tick = now => {
        if (startedAt === null) startedAt = now;
        const current = useLecteurStore.getState();
        if (current.currentTrack?.id !== store.currentTrack?.id || !current.isPlaying || !primary.isConnected || primary.paused) { cancelAutoMix(); return; }
        const progress = Math.min(1, (now - startedAt) / durationMs);
        const baseVolume = current.isMuted ? 0 : current.volume;
        primary.volume = baseVolume * Math.cos(progress * Math.PI / 2);
        secondary.volume = Math.min(1, baseVolume * plan.energyGain * Math.sin(progress * Math.PI / 2));
        if (progress >= 1) {
          if (transitionFrameRef.current) cancelAnimationFrame(transitionFrameRef.current);
          transitionFrameRef.current = 0;
          transitionStartedRef.current = false;
          primary.pause();
          transitionHandoffRef.current = { id: nextTrack.id, time: secondary.currentTime, element: secondary };
          transitionAudioRef.current = null;
          transitionPlanRef.current = null;
          useLecteurStore.getState().advanceAutoMix(nextTrack.id);
          useLecteurStore.getState().setCurrentTime(secondary.currentTime);
          return;
        }
        transitionFrameRef.current = requestAnimationFrame(tick);
      };
      transitionFrameRef.current = requestAnimationFrame(tick);
    } catch {
      cancelAutoMix();
      setQueueNotice("La transition automatique n’a pas pu démarrer ; le morceau continue normalement.");
    }
  }, [cancelAutoMix, setQueueNotice]);
  const handleAudioTimeUpdate = event => {
    const audio = event.currentTarget, now = event.timeStamp, track = useLecteurStore.getState().currentTrack;
    if (Number.isFinite(audio.duration) && audio.currentTime < audio.duration - 0.75) locallyEndedTrackRef.current = null;
    const previous = listened.current, delta = audio.currentTime - previous.position, elapsed = (now - previous.wall) / 1000;
    if (previous.id === track?.id && previous.wall && !audio.paused && !audio.seeking && audio.readyState >= 2 && delta > 0 && delta <= 2 && elapsed > 0 && elapsed < 3 && Math.abs(delta - elapsed * audio.playbackRate) < .5) { useEcouteStore.getState().record(track, Math.min(delta / audio.playbackRate, elapsed)); useIntelligenceStore.getState().sample(track,Math.min(delta / audio.playbackRate,elapsed),audio.currentTime,audio.duration); }
    listened.current = { position: audio.currentTime, wall: now, id: track?.id };
    setCurrentTime(audio.currentTime);
    const mix = transitionPlanRef.current;
    if (mix && !transitionStartedRef.current && audio.currentTime >= mix.startAt) startAutoMix(mix.plan, mix.next, transitionAudioRef.current);
    if (isLocalTrack(track) && audio.ended) handleLocalMediaEnded(event);
  };
  const handleLocalMediaEnded = event => {
    const audio = event.currentTarget;
    const state = useLecteurStore.getState();
    const activeTrack = state.currentTrack;
    // A queued `ended` from the previous source must not advance the new track.
    const activeSource = audio.currentSrc || audio.getAttribute("src") || audio.src;
    if (!audio.ended || !isLocalTrack(activeTrack) || !sameMediaSource(activeSource, activeTrack.streamUrl)) return;
    const pendingMix = transitionPlanRef.current;
    const incoming = transitionAudioRef.current;
    if (transitionStartedRef.current && pendingMix?.next?.id && incoming && !incoming.paused) {
      if (transitionFrameRef.current) cancelAnimationFrame(transitionFrameRef.current);
      transitionFrameRef.current = 0;
      incoming.volume = useLecteurStore.getState().isMuted ? 0 : useLecteurStore.getState().volume;
      transitionStartedRef.current = false;
      transitionAudioRef.current = null;
      transitionPlanRef.current = null;
      transitionHandoffRef.current = { id: pendingMix.next.id, time: incoming.currentTime, element: incoming };
      useLecteurStore.getState().advanceAutoMix(pendingMix.next.id);
      useLecteurStore.getState().setCurrentTime(incoming.currentTime);
      return;
    }
    if (locallyEndedTrackRef.current === activeTrack.id) return;
    locallyEndedTrackRef.current = activeTrack.id;
    useIntelligenceStore.getState().finish(true);
    if (countPromoSong()) startPromo(() => state.handleTrackEnd());
    else state.handleTrackEnd();
  };
  const { currentTrack, queue, currentIndex, upNextQueue, queueSourceName, recentTracks, isPlaying, volume, isMuted, isShuffled, repeatMode, lyricsOpen, queueOpen, likedTrackIds, autoMixEnabled, autoMixMode, autoMixIntensity, autoMixBeatmatching, autoMixKeepEnds, play, pause, setCurrentTime, setDuration, setVolume, toggleMute, toggleShuffle, cycleRepeatMode, toggleLyrics, toggleQueue, toggleLike, nextTrack, previousTrack, handleTrackEnd, setCurrentTrack, removeFromQueue, removeUpNext, moveQueueItem, moveUpNext, playNext } = useLecteurControlsStore();
  useEffect(() => {
    const pauseBeforePageExit = () => {
      const state = useLecteurStore.getState();
      const media = audioRef.current;
      const mediaTime = Number(media?.currentTime);
      media?.pause();
      promoAudioRef.current?.pause();
      if (state.currentTrack?.provider === "spotify") pauseSpotifyPlayback();
      useLecteurStore.setState({
        isPlaying: false,
        resumePlayback: false,
        ...(Number.isFinite(mediaTime) && mediaTime >= 0 ? { currentTime: mediaTime } : {}),
      });
      flushPlayerStorage();
    };
    window.addEventListener("pagehide", pauseBeforePageExit);
    return () => window.removeEventListener("pagehide", pauseBeforePageExit);
  }, []);
  const startPromo = useCallback(async (continuation = null) => {
    if (!promoEnabled()) { continuation?.(); return false; }
    const audio = promoAudioRef.current;
    if (!audio) { continuation?.(); return false; }
    const player = useLecteurStore.getState();
    audio.volume = player.isMuted ? 0 : Math.max(0, Math.min(1, Number(player.volume) || 0));
    promoContinuationRef.current = continuation;
    audio.currentTime = 0;
    try {
      await audio.play();
      promoPendingRef.current = false;
      setPromoPlaying(true);
      updatePromoPlayback({ playing: true, currentTime: audio.currentTime || 0, duration: Number.isFinite(audio.duration) ? audio.duration : 0 });
      return true;
    } catch {
      // Browsers can deny autoplay until a user gesture; keep the continuation and retry on input.
      promoPendingRef.current = true;
      return false;
    }
  }, []);
  useEffect(() => {
    if (promoAudioRef.current) promoAudioRef.current.volume = isMuted ? 0 : Math.max(0, Math.min(1, Number(volume) || 0));
  }, [isMuted, volume]);
  const finishPromo = useCallback(() => {
    setPromoPlaying(false);
    promoPendingRef.current = false;
    updatePromoPlayback({ playing: false, currentTime: 0 });
    const continuation = promoContinuationRef.current;
    promoContinuationRef.current = null;
    continuation?.();
  }, []);
  useEffect(() => {
    if (!userId || !claimWelcomePromo(userId)) return;
    const timer = window.setTimeout(() => { startPromo(); }, 500);
    return () => window.clearTimeout(timer);
  }, [userId, startPromo]);
  useEffect(() => {
    const retry = () => {
      if (!promoPendingRef.current || !promoEnabled()) return;
      startPromo(promoContinuationRef.current);
    };
    const onSettings = () => {
      if (!promoEnabled()) { promoAudioRef.current?.pause(); promoPendingRef.current = false; promoContinuationRef.current?.(); promoContinuationRef.current = null; setPromoPlaying(false); updatePromoPlayback({ playing: false, currentTime: 0 }); }
    };
    window.addEventListener("pointerdown", retry, { once: true, capture: true });
    window.addEventListener("keydown", retry, { once: true, capture: true });
    window.addEventListener("audiva-promo-settings-changed", onSettings);
    return () => { window.removeEventListener("pointerdown", retry, true); window.removeEventListener("keydown", retry, true); window.removeEventListener("audiva-promo-settings-changed", onSettings); };
  }, [startPromo]);
  const finishSpotifyTrack = useCallback((trackId, uri) => {
    const store = useLecteurStore.getState();
    if (store.currentTrack?.provider !== "spotify" || store.currentTrack.providerId !== trackId || spotifyEndedTrackRef.current === trackId) return;
    spotifyEndedTrackRef.current = trackId;
    useIntelligenceStore.getState().finish(true);
    if (store.repeatMode === "track") {
      const playback = getSpotifyPlayback();
      const deviceId = playback.remoteDeviceId || playback.deviceId;
      if (deviceId && uri) spotifyRequest(`me/player/play?device_id=${encodeURIComponent(deviceId)}`, { method: "PUT", body: { uris: [uri] } }).catch(error => setQueueNotice(error.message));
    } else {
      if (countPromoSong()) {
        store.pause();
        startPromo(() => useLecteurStore.getState().handleTrackEnd());
      } else store.handleTrackEnd();
    }
  }, [setQueueNotice, startPromo]);
  useEffect(()=>{if(!queueNotice||spotifyNeedsConnection)return;if(currentTrack?.provider==="spotify"&&!isPlaying)return;const timer=setTimeout(()=>setQueueNotice(''),3500);return()=>clearTimeout(timer);},[queueNotice,spotifyNeedsConnection,currentTrack?.provider,isPlaying]);
  const nextAutoMixTrack = useLecteurStore(state => state.peekAutoMixTrack());
  useEffect(() => {
    cancelAutoMix();
    if (transitionHandoffRef.current?.id !== currentTrack?.id) transitionHandoffRef.current = null;
    if (!autoMixEnabled || autoMixKeepEnds || !isPlaying || !isLocalTrack(currentTrack) || !nextAutoMixTrack || !isLocalTrack(nextAutoMixTrack)) return;
    const isVideo = item => item?.mediaType === "video" || item?.fileInfo?.type?.startsWith("video/") || /\.mp4$/i.test(item?.fileInfo?.name || "");
    if (isVideo(currentTrack) || isVideo(nextAutoMixTrack) || !currentTrack.streamUrl || !nextAutoMixTrack.streamUrl) return;
    const secondary = new Audio();
    secondary.preload = "auto";
    secondary.src = nextAutoMixTrack.streamUrl;
    secondary.__audivaTrackId = nextAutoMixTrack.id;
    secondary.load();
    transitionAudioRef.current = secondary;
    let active = true;
    Promise.all([analyzeLocalTrack(currentTrack), analyzeLocalTrack(nextAutoMixTrack)]).then(([currentFacts, nextFacts]) => {
      if (!active || transitionAudioRef.current !== secondary) return;
      const plan = createBoundedTransitionPlan(currentFacts, nextFacts, {
        mode: autoMixMode,
        intensity: autoMixIntensity,
        beatmatching: autoMixBeatmatching,
      }, Number(audioRef.current?.duration) || Number(currentTrack.duration) || currentFacts.duration, 10);
      transitionPlanRef.current = { plan, next: nextAutoMixTrack };
      const waitForMixPoint = () => {
        if (!active || transitionStartedRef.current || transitionAudioRef.current !== secondary) return;
        const state = useLecteurStore.getState();
        const media = audioRef.current;
        if (state.currentTrack?.id !== currentTrack.id || !state.isPlaying || !media || media.paused) return;
        const remaining = plan.startAt - media.currentTime;
        if (remaining <= 0.08) {
          startAutoMix(plan, nextAutoMixTrack, secondary);
          return;
        }
        autoMixTimerRef.current = window.setTimeout(() => {
          autoMixTimerRef.current = 0;
          waitForMixPoint();
        }, Math.min(250, Math.max(35, remaining * 1000)));
      };
      waitForMixPoint();
    }).catch(() => { transitionPlanRef.current = null; });
    return () => {
      active = false;
      if (autoMixTimerRef.current) window.clearTimeout(autoMixTimerRef.current);
      autoMixTimerRef.current = 0;
      if (transitionAudioRef.current === secondary) {
        secondary.pause();
        secondary.removeAttribute("src");
        secondary.load();
        transitionAudioRef.current = null;
      }
      transitionPlanRef.current = null;
    };
  }, [autoMixEnabled, autoMixKeepEnds, autoMixMode, autoMixIntensity, autoMixBeatmatching, currentTrack, nextAutoMixTrack, isPlaying, cancelAutoMix, startAutoMix]);
  useEffect(() => {
    if (!isPlaying) cancelAutoMix();
  }, [isPlaying, cancelAutoMix]);
  useEffect(() => { manualMixRuntimeRef.current = { startAutoMix, setQueueNotice }; }, [startAutoMix, setQueueNotice]);
  useEffect(() => {
    const handleManualMix = async () => {
      const runtime = manualMixRuntimeRef.current;
      const state = useLecteurStore.getState();
      const current = state.currentTrack;
      const next = state.peekAutoMixTrack();
      const video = item => item?.mediaType === "video" || item?.fileInfo?.type?.startsWith("video/") || /\.mp4$/i.test(item?.fileInfo?.name || "");
      if (!runtime || !state.isPlaying || !isLocalTrack(current) || !isLocalTrack(next) || video(current) || video(next) || !current.streamUrl || !next.streamUrl || transitionStartedRef.current) {
        runtime?.setQueueNotice("Le mix manuel nécessite deux fichiers audio locaux, une lecture en cours et un prochain titre disponible.");
        return;
      }
      let secondary = transitionAudioRef.current;
      if (!secondary || secondary.__audivaTrackId !== next.id) {
        secondary?.pause();
        secondary?.removeAttribute("src");
        secondary = new Audio();
        secondary.preload = "auto";
        secondary.src = next.streamUrl;
        secondary.__audivaTrackId = next.id;
        secondary.load();
        transitionAudioRef.current = secondary;
      }
      const requestTrackId = current.id;
      try {
        const [currentFacts, nextFacts] = await Promise.all([analyzeLocalTrack(current), analyzeLocalTrack(next)]);
        const latest = useLecteurStore.getState();
        if (latest.currentTrack?.id !== requestTrackId || latest.peekAutoMixTrack()?.id !== next.id || !latest.isPlaying) return;
        if (secondary.readyState < 1) await new Promise(resolve => {
          const timeout = window.setTimeout(resolve, 4000);
          const ready = () => { window.clearTimeout(timeout); resolve(); };
          secondary.addEventListener("loadedmetadata", ready, { once: true });
          secondary.addEventListener("error", ready, { once: true });
        });
        const mediaDuration = Number(audioRef.current?.duration) || Number(current.duration) || currentFacts.duration;
        const currentTime = audioRef.current?.currentTime || 0;
        const plan = createBoundedTransitionPlan(currentFacts, nextFacts, {
          mode: latest.autoMixMode,
          intensity: latest.autoMixIntensity,
          beatmatching: latest.autoMixBeatmatching,
        }, mediaDuration);
        plan.duration = Math.min(plan.duration, Math.max(0, mediaDuration - currentTime) || plan.duration);
        plan.startAt = currentTime;
        transitionPlanRef.current = { plan, next };
        await runtime.startAutoMix(plan, next, secondary);
      } catch {
        if (transitionAudioRef.current === secondary) cancelAutoMix();
        runtime.setQueueNotice("Impossible de préparer ce mix ; la lecture actuelle continue.");
      }
    };
    window.addEventListener("audiva-manual-mix", handleManualMix);
    return () => window.removeEventListener("audiva-manual-mix", handleManualMix);
  }, [cancelAutoMix]);
  useEffect(() => {
    const timer = window.setInterval(async () => {
      if (getSpotifyRemoteDeviceId()) return;
      const clock = spotifyClock.current;
      const store = useLecteurStore.getState();
      if (!clock.playing || !clock.trackId || store.currentTrack?.provider !== "spotify" || store.currentTrack.providerId !== clock.trackId) return;
      const now = Date.now();
      const position = Math.min(clock.duration || Infinity, clock.position + Math.max(0, now - clock.wall) / 1000);
      if (now - clock.lastUiUpdate >= 220) {
        clock.lastUiUpdate = now;
        setCurrentTime(position);
        if (clock.duration) setDuration(clock.duration);
      }
      if (now - (clock.lastStateProbeAt || 0) >= 1500) {
        clock.lastStateProbeAt = now;
        const player = spotifyPlayerRef.current;
        if (player) player.getCurrentState().then(actualState => {
          const latest = useLecteurStore.getState();
          const actualTrack = actualState?.track_window?.current_track;
          if (!actualState || latest.currentTrack?.provider !== "spotify" || latest.currentTrack.providerId !== clock.trackId) return;
          if (actualTrack?.id !== clock.trackId) {
            if (spotifyTrackReachedEnd({ ...clock, position }, latest, 1.5)) {
              finishSpotifyTrack(clock.trackId, latest.currentTrack.uri || `spotify:track:${clock.trackId}`);
              return;
            }
            spotifyClock.current = { ...clock, playing: false, wall: Date.now() };
            useLecteurStore.getState().pause();
            setQueueNotice("Spotify a interrompu ou changé le titre en cours. Appuyez sur Lecture pour relancer le morceau sélectionné.");
            return;
          }
          const command = spotifyPlayCommandRef.current;
          const pendingPlay = command?.pending && command.trackId === clock.trackId;
          const startupGrace = command?.trackId === clock.trackId && command.confirmedAt && Date.now() - command.confirmedAt < 1800 && actualState.paused && actualState.position < 750;
          const actualPosition = Math.max(0, actualState.position || 0) / 1000;
          const actualDuration = Math.max(0, actualState.duration || 0) / 1000 || clock.duration;
          const isStaleZero = actualPosition < 0.25 && position > 2 && latest.currentTime > 1;
          const syncedPosition = isStaleZero ? position : actualPosition;
          // Spotify may briefly report `paused` with a stale position while the
          // SDK is buffering or changing devices. Advance only at the actual end.
          const atEnd = actualState.paused && actualDuration > 0 && syncedPosition >= actualDuration - 0.25;
          spotifyClock.current = { ...clock, position: syncedPosition, wall: Date.now(), duration: actualDuration, playing: !actualState.paused || atEnd || pendingPlay || startupGrace };
          setCurrentTime(syncedPosition);
          if (actualDuration) setDuration(actualDuration);
          if (atEnd) finishSpotifyTrack(clock.trackId, actualTrack.uri);
          else if (actualState.paused && latest.isPlaying && !pendingPlay && !startupGrace) useLecteurStore.setState({ isPlaying: false, currentTime: syncedPosition, duration: actualDuration || latest.duration });
        }).catch(() => {});
      }
      // The SDK can occasionally omit its final paused state. Confirm the end
      // with the player itself, then run the same guarded queue handoff.
      if (!clock.duration || position < clock.duration - 0.25 || now - spotifyEndProbeRef.current.checkedAt < 500) return;
      spotifyEndProbeRef.current = { trackId: clock.trackId, checkedAt: now };
      const player = spotifyPlayerRef.current;
      if (!player || spotifyEndedTrackRef.current === clock.trackId) return;
      try {
        const state = await player.getCurrentState();
        const track = state?.track_window?.current_track;
        if (track?.id !== clock.trackId) return;
        if (state.paused && state.duration > 0 && state.position >= state.duration - 250) finishSpotifyTrack(track.id, track.uri);
      } catch { /* SDK event remains the primary end signal. */ }
    }, 100);
    return () => window.clearInterval(timer);
  }, [finishSpotifyTrack, setCurrentTime, setDuration]);
  const initializeSpotifySdk = useCallback(() => {
    if (!window.Spotify?.Player || spotifyPlayerRef.current) return;
    const player = new window.Spotify.Player({
      name: "Audiva",
      getOAuthToken: (callback) => getSpotifyAccessToken().then(callback).catch((error) => {
        if (isSpotifyNetworkError(error)) {
          setSpotifyNeedsConnection(false);
          setQueueNotice("Connexion Internet interrompue. Votre session Spotify est conservée ; réessayez quand le réseau revient.");
          return;
        }
        setSpotifyNeedsConnection(true);
        setQueueNotice("Votre autorisation de lecture a expiré. Reconnectez votre compte pour reprendre.");
      }),
      volume: useLecteurStore.getState().isMuted ? 0 : useLecteurStore.getState().volume,
    });
    spotifyPlayerRef.current = player;
    registerSpotifyPlayback(player);
    player.addListener("ready", ({ device_id: deviceId }) => {
      updateSpotifyPlaybackDevice(deviceId);
      setSpotifyDeviceId(deviceId);
      setSpotifyReady(true);
      setSpotifyNeedsConnection(false);
      setQueueNotice("");
    });
    player.addListener("not_ready", () => {
      updateSpotifyPlaybackDevice(null);
      setSpotifyDeviceId(null);
      setSpotifyReady(false);
      if (getSpotifyRemoteDeviceId()) return;
      if (useLecteurStore.getState().currentTrack?.provider === "spotify") useLecteurStore.getState().pause();
      setQueueNotice("Le lecteur s’est déconnecté. Réessayez dans quelques instants.");
    });
    player.addListener("player_state_changed", (state) => {
      if (!state || getSpotifyRemoteDeviceId()) return;
      noteSpotifyPlaybackState(state);
      const spotifyTrack = state.track_window?.current_track;
      const store = useLecteurStore.getState();
      if (!spotifyTrack || store.currentTrack?.provider !== "spotify" || store.currentTrack.providerId !== spotifyTrack.id) {
        const endedClock = spotifyClock.current;
        if (state.paused && spotifyTrackReachedEnd(endedClock, store, 1.5)) {
          finishSpotifyTrack(endedClock.trackId, store.currentTrack.uri || `spotify:track:${endedClock.trackId}`);
        }
        return;
      }
      flushQueuedSpotifySeek(spotifyTrack.id);
      const previousClock = spotifyClock.current;
      const sameClockTrack = previousClock.trackId === spotifyTrack.id;
      const pendingCommand = spotifyPlayCommandRef.current;
      const commandPending = pendingCommand?.pending && pendingCommand.trackId === spotifyTrack.id;
      const reportedPosition = Math.max(0, state.position || 0) / 1000;
      const reportedDuration = Math.max(0, state.duration || 0) / 1000;
      const startupGrace = pendingCommand?.trackId === spotifyTrack.id && pendingCommand.confirmedAt && Date.now() - pendingCommand.confirmedAt < 1800 && state.paused && reportedPosition < 0.75;
      const clockElapsed = sameClockTrack && previousClock.playing ? Math.max(0, (Date.now() - previousClock.wall) / 1000) : 0;
      const predictedPosition = previousClock.position + Math.min(clockElapsed, 2);
      // The SDK can emit a transient zero-position / zero-duration state while
      // transferring devices. Keep the last valid clock instead of flashing 00:00.
      const keepClock = sameClockTrack && (!commandPending || startupGrace) && reportedPosition < 0.25 && predictedPosition > 2 && store.currentTime > 1;
      const position = keepClock ? predictedPosition : reportedPosition;
      const duration = reportedDuration || (sameClockTrack ? previousClock.duration : 0) || Number(store.currentTrack.duration) || 0;
      const isActuallyPlaying = (commandPending || startupGrace) && state.paused ? store.isPlaying : !state.paused;
      const now = Date.now();
      spotifyClock.current = { position, wall: now, duration, trackId: spotifyTrack.id, playing: isActuallyPlaying, lastUiUpdate: now, lastStateProbeAt: previousClock.lastStateProbeAt || 0 };
      const previous = listened.current;
      if (previous.id !== store.currentTrack.id) {
        useIntelligenceStore.getState().start(store.currentTrack, position);
      } else {
        const delta = position - previous.position;
        const elapsed = previous.wall ? (now - previous.wall) / 1000 : 0;
        if (!state.paused && delta > 0 && delta <= 2 && elapsed > 0 && elapsed < 3 && Math.abs(delta - elapsed) < 0.6) {
          useEcouteStore.getState().record(store.currentTrack, delta);
          useIntelligenceStore.getState().sample(store.currentTrack, delta, position, duration);
        }
      }
      listened.current = { position, wall: now, id: store.currentTrack.id };
      useLecteurStore.setState({
        currentTime: position,
        duration,
        isPlaying: isActuallyPlaying,
      });
      if (!duration) return;
      if (position < duration - 1.5) {
        spotifyEndedTrackRef.current = null;
        spotifyEndProbeRef.current = { trackId: spotifyTrack.id, checkedAt: 0 };
      }
      const atEnd = state.paused && !commandPending && position >= duration - 0.7;
      if (atEnd) finishSpotifyTrack(spotifyTrack.id, spotifyTrack.uri);
    });
    player.addListener("authentication_error", () => {
      if (getSpotifyRemoteDeviceId()) return;
      if (typeof navigator !== "undefined" && !navigator.onLine) {
        setSpotifyNeedsConnection(false);
        setQueueNotice("Connexion Internet interrompue. Votre session Spotify est conservée ; la lecture reprendra après reconnexion.");
        return;
      }
      setSpotifyNeedsConnection(true);
      setSpotifyReady(false);
      useLecteurStore.getState().pause();
      setQueueNotice("Votre autorisation de lecture a expiré. Reconnectez votre compte pour reprendre.");
    });
    player.addListener("account_error", () => {
      if (getSpotifyRemoteDeviceId()) return;
      setSpotifyReady(false);
      useLecteurStore.getState().pause();
      setQueueNotice("Le lecteur intégré exige un compte Premium.");
    });
    player.addListener("initialization_error", ({ message }) => {
      if (getSpotifyRemoteDeviceId()) return;
      setSpotifyReady(false);
      setQueueNotice(message || "Le lecteur ne peut pas démarrer dans ce navigateur.");
    });
    player.addListener("playback_error", ({ message }) => {
      if (getSpotifyRemoteDeviceId()) return;
      useLecteurStore.getState().pause();
      setQueueNotice(message || "Impossible de lire ce titre pour le moment.");
    });
    player.addListener("autoplay_failed", () => {
      if (getSpotifyRemoteDeviceId()) return;
      useLecteurStore.getState().pause();
      setQueueNotice("Touchez Lecture pour démarrer le morceau dans Audiva.");
    });
    player.connect().then((connected) => {
      if (!connected && !getSpotifyRemoteDeviceId()) setQueueNotice("Impossible de démarrer le lecteur intégré.");
    }).catch(() => { if (!getSpotifyRemoteDeviceId()) setQueueNotice("Impossible de démarrer le lecteur intégré."); });
  }, [finishSpotifyTrack, setQueueNotice]);
  useEffect(() => {
    const onOffline = () => {
      if (useLecteurStore.getState().currentTrack?.provider === "spotify") {
        setSpotifyNeedsConnection(false);
        setQueueNotice("Vous êtes hors ligne. Votre session Spotify est conservée ; les commandes reprendront avec le réseau.");
      }
    };
    const onOnline = () => {
      if (!hasSpotifySession()) return;
      setSpotifyNeedsConnection(false);
      setQueueNotice("");
      spotifyPlayerRef.current?.connect?.().catch(() => {});
    };
    window.addEventListener("offline", onOffline);
    window.addEventListener("online", onOnline);
    return () => { window.removeEventListener("offline", onOffline); window.removeEventListener("online", onOnline); };
  }, [setQueueNotice]);
  useEffect(() => {
    const initializeTimer = window.setTimeout(() => {
      setSpotifySdkEnabled(Boolean(hasSpotifySession() && spotifyHasStreamingScope()));
    }, 0);
    if (sessionStorage.getItem("audiva-spotify-resume") === "1") {
      sessionStorage.removeItem("audiva-spotify-resume");
      const savedTrack = useLecteurStore.getState().currentTrack;
      if (savedTrack && !isLocalTrack(savedTrack)) useLecteurStore.getState().play();
    }
    return () => window.clearTimeout(initializeTimer);
  }, []);
  useEffect(() => {
    let active = true;
    const timer = window.setTimeout(async () => {
      const savedDeviceId = getSpotifyRemoteDeviceId();
      if (!savedDeviceId || !hasSpotifySession()) return;
      try {
        const result = await spotifyRequest("me/player/devices");
        if (!active) return;
        if (result.devices?.some(device => device.id === savedDeviceId)) setRemoteSpotifyDeviceId(savedDeviceId);
        else setSpotifyRemoteDevice(null);
      } catch { /* The normal Spotify session can still be used if reconnect validation is offline. */ }
    }, 0);
    return () => { active = false; window.clearTimeout(timer); };
  }, []);
  useEffect(() => {
    if (!remoteSpotifyDeviceId) return;
    let active = true;
    let inFlight = false;
    const syncRemotePlayback = async () => {
      if (inFlight || !hasSpotifySession()) return;
      inFlight = true;
      try {
        const playback = await spotifyRequest("me/player");
        if (!active) return;
        if (playback.device?.id && playback.device.id !== remoteSpotifyDeviceId) {
          setQueueNotice(`Spotify indique que la lecture est passée sur ${playback.device.name || "un autre appareil"}. Sélectionnez-le dans Appareils Spotify pour reprendre la synchronisation.`);
          return;
        }
        const item = playback.item;
        if (!item || item.type !== "track" || !item.id) {
          const endedClock = spotifyClock.current;
          const current = useLecteurStore.getState();
          if (spotifyTrackReachedEnd(endedClock, current, 2.5)) {
            finishSpotifyTrack(endedClock.trackId, current.currentTrack.uri || `spotify:track:${endedClock.trackId}`);
            return;
          }
          if (playback.device?.id === remoteSpotifyDeviceId) {
            useLecteurStore.setState({ isPlaying: Boolean(playback.is_playing), resumePlayback: false });
            if (!playback.is_playing) setQueueNotice(`Connecté à ${playback.device.name || "l’appareil Spotify"}. Lancez un titre sur cet appareil pour l’afficher dans Audiva.`);
          }
          return;
        }
        const remoteTrack = spotifyItem(item, "tracks");
        const position = Math.max(0, Number(playback.progress_ms) || 0) / 1000;
        const duration = Math.max(0, Number(item.duration_ms) || 0) / 1000;
        if (duration > 0 && position < duration - 1.5 && spotifyEndedTrackRef.current === remoteTrack.providerId) spotifyEndedTrackRef.current = null;
        const store = useLecteurStore.getState();
        const previousClock = spotifyClock.current;
        if (previousClock.trackId && remoteTrack.providerId !== previousClock.trackId && spotifyTrackReachedEnd(previousClock, store, 2.5)) {
          finishSpotifyTrack(previousClock.trackId, store.currentTrack.uri || `spotify:track:${previousClock.trackId}`);
          return;
        }
        const matchesCurrent = store.currentTrack?.provider === "spotify" && store.currentTrack.providerId === remoteTrack.providerId;
        const queueIndex = store.queue.findIndex(track => track.provider === "spotify" && track.providerId === remoteTrack.providerId);
        const queue = queueIndex >= 0
          ? store.queue.map((track, index) => index === queueIndex ? remoteTrack : track)
          : [remoteTrack, ...store.queue.filter(track => track.id !== remoteTrack.id)].slice(0, 80);
        const currentIndex = queueIndex >= 0 ? queueIndex : 0;
        const now = Date.now();
        spotifyClock.current = { position, wall: now, duration, trackId: remoteTrack.providerId, playing: Boolean(playback.is_playing), lastUiUpdate: now, lastStateProbeAt: now };
        useLecteurStore.setState({
          currentTrack: remoteTrack,
          queue,
          currentIndex,
          queueSourceName: `Spotify Connect · ${playback.device?.name || "Appareil"}`,
          currentTime: position,
          duration,
          isPlaying: Boolean(playback.is_playing),
          isShuffled: typeof playback.shuffle_state === "boolean" ? playback.shuffle_state : store.isShuffled,
          repeatMode: playback.repeat_state === "track" ? "track" : playback.repeat_state === "context" ? "queue" : playback.repeat_state === "off" ? "off" : store.repeatMode,
          resumePlayback: false,
          recentTracks: matchesCurrent ? store.recentTracks : [remoteTrack, ...store.recentTracks.filter(track => track.id !== remoteTrack.id)].slice(0, 30),
        });
        setQueueNotice("");
      } catch (error) {
        if (active) setQueueNotice(error?.message || "Impossible de synchroniser la session Spotify distante.");
      } finally { inFlight = false; }
    };
    const initial = window.setTimeout(syncRemotePlayback, 250);
    const interval = window.setInterval(syncRemotePlayback, 1800);
    return () => { active = false; window.clearTimeout(initial); window.clearInterval(interval); };
  }, [remoteSpotifyDeviceId, finishSpotifyTrack]);
  useEffect(() => {
    const onRemoteError = event => {
      const message = String(event.detail || "");
      if (/cannot perform operation;\s*no list was loaded/i.test(message)) {
        setQueueNotice("Spotify n’a pas encore chargé la file de lecture. Lancez un titre, puis réessayez.");
        return;
      }
      setQueueNotice(message || "La commande Spotify a échoué.");
    };
    const onRemoteDisconnect = () => { setRemoteSpotifyDeviceId(null); setQueueNotice("Lecture locale activée ; la session Spotify distante est mise en pause."); };
    window.addEventListener("audiva-spotify-remote-error", onRemoteError);
    window.addEventListener("audiva-spotify-remote-disconnected", onRemoteDisconnect);
    return () => { window.removeEventListener("audiva-spotify-remote-error", onRemoteError); window.removeEventListener("audiva-spotify-remote-disconnected", onRemoteDisconnect); };
  }, []);
  useEffect(() => {
    const saved = useLecteurStore.getState();
    if (!spotifyReady || !saved.resumePlayback || saved.currentTrack?.provider !== "spotify") return;
    useLecteurStore.setState({ resumePlayback: false, isPlaying: true });
  }, [spotifyReady, currentTrack?.id]);
  useEffect(() => () => {
    const player = spotifyPlayerRef.current;
    spotifyPlayerRef.current = null;
    clearSpotifyPlayback(player);
    player?.disconnect();
  }, []);
  useEffect(()=>{
    let observer,frame;
    const measure=()=>{const slot=document.getElementById('audiva-video-slot');if(!slot){setVideoRect(null);return;}const r=slot.getBoundingClientRect();setVideoRect({top:r.top,left:r.left,width:r.width,height:r.height,borderRadius:window.matchMedia('(max-width: 767px)').matches?0:18});};
    frame=requestAnimationFrame(()=>{measure();const slot=document.getElementById('audiva-video-slot');if(slot){observer=new ResizeObserver(measure);observer.observe(slot);}});
    window.addEventListener('resize',measure);window.addEventListener('scroll',measure,true);
    return()=>{cancelAnimationFrame(frame);observer?.disconnect();window.removeEventListener('resize',measure);window.removeEventListener('scroll',measure,true);};
  },[pathname,currentTrack?.id]);
  useEffect(()=>{useIntelligenceStore.getState().hydrate();const flush=()=>useIntelligenceStore.getState().commit();window.addEventListener('pagehide',flush);document.addEventListener('visibilitychange',flush);return()=>{flush();window.removeEventListener('pagehide',flush);document.removeEventListener('visibilitychange',flush);};},[]);
  useEffect(()=>{useIntelligenceStore.getState().finish(false);},[currentTrack?.id]);
  const { playerVisible, setPlayerVisible, playerStyle, setPlayerStyle } = useUiStore();
  const openMiniPlayer = useCallback(async () => {
    if (!document.pictureInPictureEnabled || typeof documentPictureInPicture === "undefined" || !documentPictureInPicture.requestWindow) {
      setQueueNotice("Le mini-player flottant n’est pas pris en charge par ce navigateur. Essayez Chrome ou Edge sur ordinateur.");
      return;
    }
    try {
      const existingPip = documentPictureInPicture.window;
      if (existingPip && !existingPip.closed) existingPip.close();
      const availableWidth = Math.min(window.screen?.availWidth || window.innerWidth || 520, window.innerWidth || window.screen?.availWidth || 520);
      const availableHeight = Math.min(window.screen?.availHeight || window.innerHeight || 720, window.innerHeight || window.screen?.availHeight || 720);
      const pipWidth = Math.max(280, Math.min(520, availableWidth - 32));
      const pipHeight = Math.max(260, Math.min(390, Math.round(pipWidth * 0.69), availableHeight - 72));
      const pip = await documentPictureInPicture.requestWindow({ width: pipWidth, height: pipHeight });
      const style = pip.document.createElement("style");
      style.textContent = `*{box-sizing:border-box}html,body{width:100%;height:100%;margin:0;overflow:hidden}body{background:#0b111c;color:#f5f7fc;font:13px/1.35 system-ui,-apple-system,BlinkMacSystemFont,sans-serif}#audiva-pip-root{height:100%;padding:0}.pip-card{position:relative;height:100%;display:grid;grid-template-columns:76px minmax(0,1fr);gap:13px;align-items:start;padding:14px;border:1px solid rgba(255,255,255,.14);border-radius:16px;background:linear-gradient(135deg,rgba(23,37,59,.96),rgba(10,18,31,.98));box-shadow:0 8px 25px rgba(0,0,0,.3),inset 0 1px rgba(255,255,255,.12);overflow:hidden}.pip-card:before{content:'';position:absolute;inset:0;background:radial-gradient(ellipse at 8% 0%,rgba(88,146,235,.17),transparent 62%);pointer-events:none}.pip-cover{position:relative;width:76px;height:76px;object-fit:cover;border-radius:10px;background:#182234;box-shadow:0 5px 18px #0005;margin-top:28px}.pip-main{position:relative;min-width:0}.pip-heading{display:flex;align-items:center;justify-content:space-between;gap:10px}.pip-title{font-size:14px;font-weight:700;letter-spacing:-.02em;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}.pip-artist{color:rgba(239,243,250,.7);font-size:12px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;margin-top:3px}.pip-controls{display:flex;align-items:center;gap:8px;margin-top:8px}.pip-time{margin-right:auto;color:rgba(239,243,250,.62);font-size:10px;font-variant-numeric:tabular-nums}.pip-controls button{width:28px!important;height:28px!important;min-width:28px!important;padding:0!important;display:grid!important;place-items:center;border:1px solid rgba(255,255,255,.13)!important;border-radius:50%!important;background:rgba(255,255,255,.055)!important;color:rgba(244,247,252,.88)!important;box-shadow:none!important;transition:background .16s,color .16s,transform .16s}.pip-controls button:hover{background:rgba(255,255,255,.14)!important;color:white!important;transform:scale(1.05)}.pip-controls .pip-play{width:32px!important;height:32px!important;min-width:32px!important;background:linear-gradient(145deg,#d9e8ff,#8fb8f5)!important;border-color:rgba(255,255,255,.5)!important;color:#101b2b!important}.pip-controls .pip-play:hover{background:#e8f1ff!important;color:#101b2b!important}.pip-close{opacity:.8}.pip-progress{position:relative;width:100%;height:3px;accent-color:#b8d1f7;display:block;margin:7px 0 0;cursor:pointer}.pip-brand{position:absolute;right:1px;top:-1px;font-size:8px;font-weight:700;letter-spacing:.17em;color:rgba(230,237,249,.45)}.pip-upnext{position:relative;margin-top:8px;padding-top:6px;border-top:1px solid rgba(255,255,255,.1)}.pip-upnext-label{display:block;margin-bottom:3px;color:rgba(230,237,249,.48);font-size:8px;font-weight:750;letter-spacing:.12em;text-transform:uppercase}.pip-next-track{display:flex;align-items:center;gap:7px;min-width:0;padding:2px 0}.pip-next-number{width:12px;flex:none;color:rgba(230,237,249,.46);font-size:9px}.pip-next-copy{min-width:0;overflow:hidden}.pip-next-title,.pip-next-artist{display:block;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}.pip-next-title{font-size:10px;font-weight:650}.pip-next-artist{color:rgba(239,243,250,.58);font-size:9px}.pip-empty{color:rgba(239,243,250,.55);font-size:10px;padding:3px 0}html[data-theme=apple] body{background:#e9edf3;color:#17202d}html[data-theme=apple] .pip-card{border-color:rgba(255,255,255,.82);background:linear-gradient(135deg,rgba(255,255,255,.88),rgba(239,243,249,.82));box-shadow:0 8px 25px rgba(32,47,68,.16),inset 0 1px rgba(255,255,255,.95);backdrop-filter:blur(30px) saturate(1.7);-webkit-backdrop-filter:blur(30px) saturate(1.7)}html[data-theme=apple] .pip-card:before{background:radial-gradient(ellipse at 8% 0%,rgba(255,255,255,.78),transparent 64%)}html[data-theme=apple] .pip-title{color:#171d27}html[data-theme=apple] .pip-artist,html[data-theme=apple] .pip-time,html[data-theme=apple] .pip-next-artist,html[data-theme=apple] .pip-empty{color:rgba(27,37,51,.62)}html[data-theme=apple] .pip-brand,html[data-theme=apple] .pip-upnext-label,html[data-theme=apple] .pip-next-number{color:rgba(29,42,61,.5)}html[data-theme=apple] .pip-upnext{border-color:rgba(35,49,68,.13)}html[data-theme=apple] .pip-controls button{border-color:rgba(35,49,68,.12)!important;background:rgba(255,255,255,.48)!important;color:#273347!important}html[data-theme=apple] .pip-controls button:hover{background:rgba(255,255,255,.82)!important;color:#111a29!important}html[data-theme=apple] .pip-controls .pip-play{background:linear-gradient(145deg,#38465c,#19273d)!important;color:#fff!important;border-color:rgba(255,255,255,.28)!important}html[data-theme=apple] .pip-controls .pip-play:hover{background:#101b2c!important;color:white!important}html[data-theme=apple] .pip-progress{accent-color:#35445b}`;
      style.textContent += `.pip-upnext{margin-top:7px;padding-top:6px}.pip-upnext-head{display:flex;align-items:center;justify-content:space-between;gap:8px;margin-bottom:6px}.pip-upnext-label{margin:0}.pip-queue-count{margin-left:auto;color:rgba(230,237,249,.46);font-size:8px;font-variant-numeric:tabular-nums}.pip-queue-nav{display:flex;gap:4px}.pip-queue-nav button{display:grid!important;width:21px!important;height:21px!important;min-width:21px!important;place-items:center;padding:0!important;border:1px solid rgba(106,160,255,.28)!important;border-radius:6px!important;background:rgba(29,77,154,.2)!important;color:#8ec7ff!important}.pip-queue-nav button:disabled{opacity:.3;cursor:default}.pip-queue-rail{display:flex;gap:7px;overflow-x:auto;overscroll-behavior-x:contain;scroll-snap-type:x mandatory;scrollbar-width:thin;scrollbar-color:rgba(63,144,255,.58) transparent;padding:1px 1px 5px}.pip-queue-rail::-webkit-scrollbar{height:4px}.pip-queue-rail::-webkit-scrollbar-thumb{border-radius:5px;background:rgba(63,144,255,.55)}.pip-next-card{position:relative;display:flex;flex:0 0 94px;min-width:0;flex-direction:column;align-items:center;gap:5px;scroll-snap-align:start;padding:7px 6px 6px;border:1px solid rgba(55,139,255,.42);border-radius:9px;background:linear-gradient(145deg,rgba(26,72,151,.48),rgba(7,18,38,.86));box-shadow:0 0 14px rgba(0,91,255,.18),inset 0 1px rgba(117,180,255,.12);transition:transform .16s,border-color .16s,box-shadow .16s}.pip-next-card:hover{transform:translateY(-2px);border-color:rgba(89,177,255,.85);box-shadow:0 0 18px rgba(0,120,255,.32),inset 0 1px rgba(117,180,255,.2)}.pip-next-art-frame{position:relative;display:grid;width:54px;height:54px;flex:none;place-items:center;padding:3px;border:1px solid rgba(54,147,255,.8);border-radius:8px;background:linear-gradient(145deg,rgba(23,95,220,.76),rgba(8,23,54,.96));box-shadow:0 0 12px rgba(0,109,255,.55),inset 0 0 9px rgba(54,151,255,.3)}.pip-next-cover{width:100%;height:100%;border-radius:5px;object-fit:cover}.pip-next-number{position:absolute;top:3px;left:4px;z-index:1;display:grid;width:15px;height:15px;place-items:center;border:1px solid rgba(139,198,255,.45);border-radius:50%;background:rgba(4,15,36,.85);color:#d7ecff;font-size:8px}.pip-next-copy{width:100%;text-align:center}.pip-next-title{font-size:9px;font-weight:700}.pip-next-artist{margin-top:2px;font-size:8px}.pip-empty{padding:10px 0}.pip-next-card{cursor:default}html[data-theme=apple] .pip-queue-count{color:rgba(29,42,61,.5)}html[data-theme=apple] .pip-queue-nav button{border-color:rgba(54,116,197,.25)!important;background:rgba(255,255,255,.72)!important;color:#1765bd!important}html[data-theme=apple] .pip-next-card{border-color:rgba(54,116,197,.34);background:linear-gradient(145deg,rgba(224,239,255,.9),rgba(247,250,255,.92));box-shadow:0 5px 14px rgba(25,95,180,.13),inset 0 1px white}html[data-theme=apple] .pip-next-card:hover{border-color:rgba(45,124,211,.7);box-shadow:0 7px 18px rgba(25,95,180,.22)}html[data-theme=apple] .pip-next-art-frame{border-color:rgba(47,126,219,.75);background:linear-gradient(145deg,#80baff,#d9eaff);box-shadow:0 0 12px rgba(45,124,211,.28)}html[data-theme=apple] .pip-next-number{border-color:rgba(45,100,170,.22);background:rgba(255,255,255,.9);color:#27466e}`;
      style.textContent += `.pip-card{grid-template-columns:minmax(0,1fr);grid-template-rows:auto auto;gap:18px;padding:24px;border-radius:28px}.pip-cover{width:218px;height:218px;margin:0;border-radius:22px}.pip-current{display:grid;grid-template-columns:218px minmax(0,1fr);gap:28px;align-items:center;min-width:0}.pip-main{padding-top:0}.pip-brand{top:-5px;right:2px;font-size:11px;letter-spacing:.2em}.pip-heading{padding-right:90px}.pip-title{font-size:38px;line-height:1.1}.pip-artist{margin-top:8px;font-size:27px}.pip-progress{height:8px;margin:18px 0 0;accent-color:#30384a}.pip-controls{gap:14px;margin-top:18px}.pip-time{font-size:21px}.pip-controls button{width:54px!important;height:54px!important;min-width:54px!important;border-radius:50%!important;background:rgba(255,255,255,.52)!important;color:#151b29!important;box-shadow:0 4px 12px rgba(27,39,60,.12)!important}.pip-controls .pip-play{width:68px!important;height:68px!important;min-width:68px!important;background:#141a27!important;color:white!important;border-color:rgba(20,26,39,.14)!important}.pip-controls .pip-close{margin-left:4px}.pip-upnext{margin-top:0;padding-top:0;border-top:0}.pip-upnext-head{margin-bottom:12px}.pip-upnext-label{font-size:24px;letter-spacing:.025em;color:inherit}.pip-queue-count{font-size:17px;margin-right:10px}.pip-queue-nav button{width:44px!important;height:44px!important;min-width:44px!important;border-radius:12px!important}.pip-queue-nav svg{width:22px;height:22px}.pip-queue-rail{gap:16px;align-items:stretch;padding:0 4px 10px;scrollbar-width:none}.pip-queue-rail::-webkit-scrollbar{display:none}.pip-next-card{flex:0 0 194px;gap:7px;padding:14px 12px 12px;border-radius:22px;border-color:rgba(60,126,241,.17);background:linear-gradient(145deg,rgba(255,255,255,.58),rgba(246,248,253,.5));box-shadow:0 10px 22px rgba(39,56,91,.1),inset 0 1px rgba(255,255,255,.9);cursor:pointer}.pip-next-card[data-selected=true]{border:2px solid #4488ff;padding:13px 11px 11px;background:linear-gradient(145deg,rgba(255,255,255,.88),rgba(237,244,255,.8));box-shadow:0 0 0 5px rgba(65,131,255,.08),0 12px 25px rgba(49,105,209,.17)}.pip-next-art-frame{width:130px;height:130px;padding:4px;border-radius:20px;border-color:rgba(99,148,222,.34);background:linear-gradient(145deg,#edf4ff,#fff);box-shadow:0 8px 18px rgba(32,65,118,.2),inset 0 1px white}.pip-next-cover{border-radius:15px}.pip-next-number{top:12px;left:12px;width:36px;height:36px;border:0;background:rgba(255,255,255,.94);color:#172033;font-size:17px;font-weight:750;box-shadow:0 3px 9px rgba(32,45,68,.12)}.pip-next-copy{padding-top:3px}.pip-next-title{font-size:17px;line-height:1.15}.pip-next-artist{margin-top:4px;font-size:15px}.pip-empty{padding:30px 0;font-size:15px}html[data-theme=apple] body{background:#edf0f8}html[data-theme=apple] .pip-card{border-radius:28px;border-color:rgba(255,255,255,.92);background:linear-gradient(140deg,rgba(250,251,255,.97),rgba(232,237,248,.96));box-shadow:0 18px 45px rgba(51,69,107,.18),inset 0 1px rgba(255,255,255,.98);backdrop-filter:blur(32px) saturate(1.5)}html[data-theme=apple] .pip-title{font-size:38px;color:#10131a}html[data-theme=apple] .pip-artist,html[data-theme=apple] .pip-time{color:#737d91}html[data-theme=apple] .pip-progress{accent-color:#171c2a}html[data-theme=apple] .pip-controls .pip-play{background:#151a26!important;color:#fff!important}html[data-theme=apple] .pip-upnext-label{color:#10131a}html[data-theme=apple] .pip-queue-count{color:#737d91}html[data-theme=apple] .pip-queue-nav button{border-color:rgba(35,49,68,.12)!important;background:rgba(255,255,255,.8)!important;color:#171d27!important;box-shadow:0 3px 10px rgba(32,47,68,.1)!important}html[data-theme=apple] .pip-next-card{border-color:rgba(58,76,111,.12);background:linear-gradient(145deg,rgba(255,255,255,.78),rgba(242,245,251,.84));box-shadow:0 8px 20px rgba(34,51,83,.1),inset 0 1px white}html[data-theme=apple] .pip-next-card[data-selected=true]{border-color:#4b86f5;background:linear-gradient(145deg,#fff,#edf3ff);box-shadow:0 0 0 5px rgba(65,131,255,.08),0 12px 25px rgba(49,105,209,.14)}html[data-theme=apple] .pip-next-art-frame{border-color:rgba(90,129,185,.35);background:linear-gradient(145deg,#edf4ff,#fff)}html[data-theme=apple] .pip-next-number{background:rgba(255,255,255,.96);color:#18243a}`;
      style.textContent += `.pip-card{align-content:start}.pip-brand-mark{display:none}.pip-current{padding:4px 4px 12px;border-bottom:1px solid rgba(255,255,255,.1)}.pip-queue-stage{display:grid;grid-template-columns:52px minmax(0,1fr) 52px;align-items:center;gap:10px}.pip-rail-arrow{display:grid!important;width:52px!important;height:52px!important;min-width:52px!important;place-items:center;border:1px solid rgba(255,255,255,.12)!important;border-radius:50%!important;background:rgba(255,255,255,.52)!important;color:#151b29!important;box-shadow:0 4px 14px rgba(27,39,60,.12)!important}.pip-rail-arrow:disabled{opacity:.28;cursor:default}.pip-next-card{appearance:none;color:#151b29;font:inherit;text-align:center;cursor:pointer}.pip-next-card:hover{transform:translateY(-2px)}.pip-next-card[data-selected=true]{transform:translateY(-1px)}.pip-next-title{color:#10131a}.pip-next-artist{color:#6f788b}html[data-theme=apple] .pip-current{border-color:rgba(37,53,78,.12)}html[data-theme=apple] .pip-rail-arrow{border-color:rgba(35,49,68,.12)!important;background:rgba(255,255,255,.82)!important;color:#171d27!important;box-shadow:0 4px 14px rgba(32,47,68,.1)!important}html[data-theme=apple] .pip-next-card{color:#151b29}html[data-theme=apple] .pip-next-title{color:#11151d}html[data-theme=apple] .pip-next-artist{color:#737d91}html[data-theme=apple] .pip-brand-mark{display:inline}`;
      style.textContent += `.pip-next-card{border-color:rgba(61,151,255,.34);background:linear-gradient(145deg,rgba(25,68,137,.55),rgba(7,18,39,.92));box-shadow:0 8px 22px rgba(0,65,180,.22),inset 0 1px rgba(125,185,255,.14);color:#f1f6ff}.pip-next-title{color:#f6f8fc}.pip-next-artist{color:rgba(220,231,249,.62)}.pip-next-art-frame{border-color:rgba(60,150,255,.72);background:linear-gradient(145deg,#164fa9,#071a3b);box-shadow:0 0 18px rgba(0,110,255,.42),inset 0 0 10px rgba(65,153,255,.22)}.pip-next-number{background:rgba(5,17,40,.92);color:#e7f2ff;border:1px solid rgba(130,190,255,.38)}.pip-rail-arrow{background:rgba(20,45,83,.72)!important;border-color:rgba(104,166,255,.24)!important;color:#d7eaff!important}html[data-theme=apple] .pip-next-card{color:#151b29}html[data-theme=apple] .pip-next-title{color:#11151d}html[data-theme=apple] .pip-next-artist{color:#737d91}html[data-theme=apple] .pip-next-art-frame{background:linear-gradient(145deg,#edf4ff,#fff)}html[data-theme=apple] .pip-next-number{background:rgba(255,255,255,.96);color:#18243a;border:0}`;
      style.textContent += `.pip-card{gap:8px;padding:12px;border-radius:18px}.pip-current{grid-template-columns:112px minmax(0,1fr);gap:14px;padding:1px 1px 8px}.pip-cover{width:112px;height:112px;border-radius:13px}.pip-brand{font-size:8px;top:-1px}.pip-heading{padding-right:54px}.pip-title,html[data-theme=apple] .pip-title{font-size:21px;line-height:1.06}.pip-artist{margin-top:4px;font-size:16px}.pip-progress{height:4px;margin-top:9px}.pip-controls{gap:5px;margin-top:8px}.pip-time{font-size:11px}.pip-controls button{width:30px!important;height:30px!important;min-width:30px!important}.pip-controls .pip-play{width:42px!important;height:42px!important;min-width:42px!important}.pip-controls button svg{width:16px;height:16px}.pip-controls .pip-play svg{width:21px;height:21px}.pip-upnext-head{margin-bottom:5px}.pip-upnext-label{font-size:14px}.pip-queue-count{font-size:10px;margin-right:3px}.pip-queue-nav{gap:3px}.pip-queue-nav button{width:26px!important;height:26px!important;min-width:26px!important;border-radius:8px!important}.pip-queue-nav svg{width:15px;height:15px}.pip-queue-stage{grid-template-columns:28px minmax(0,1fr) 28px;gap:4px}.pip-rail-arrow{width:28px!important;height:28px!important;min-width:28px!important}.pip-rail-arrow svg{width:16px;height:16px}.pip-queue-rail{gap:7px;padding:0 1px 4px}.pip-next-card{flex-basis:106px;gap:4px;padding:7px 5px 6px;border-radius:12px}.pip-next-card[data-selected=true]{padding:6px 4px 5px}.pip-next-art-frame{width:66px;height:66px;padding:3px;border-radius:10px}.pip-next-cover{border-radius:7px}.pip-next-number{top:6px;left:6px;width:21px;height:21px;font-size:10px}.pip-next-title{font-size:10px;line-height:1.1}.pip-next-artist{margin-top:2px;font-size:9px}.pip-empty{padding:10px 0;font-size:10px}`;
      style.textContent += `@media(max-width:500px){.pip-card{padding:9px;gap:7px;border-radius:15px}.pip-current{grid-template-columns:82px minmax(0,1fr);gap:10px;padding-bottom:7px}.pip-cover{width:82px;height:82px;border-radius:10px}.pip-main{padding-top:8px}.pip-brand{top:-8px;font-size:7px}.pip-heading{padding-right:0}.pip-title,html[data-theme=apple] .pip-title{font-size:16px;line-height:1.08}.pip-artist{margin-top:3px;font-size:12px}.pip-progress{margin-top:7px;height:3px}.pip-controls{display:flex;flex-wrap:wrap;justify-content:space-between;gap:5px;margin-top:5px}.pip-time{width:100%;margin:0;font-size:10px}.pip-controls button{width:27px!important;height:27px!important;min-width:27px!important}.pip-controls .pip-play{width:34px!important;height:34px!important;min-width:34px!important}.pip-controls button svg{width:15px;height:15px}.pip-controls .pip-play svg{width:18px;height:18px}.pip-upnext-label{font-size:12px}.pip-queue-count{font-size:9px}.pip-queue-nav button{width:23px!important;height:23px!important;min-width:23px!important}.pip-queue-nav svg{width:13px;height:13px}.pip-queue-stage{grid-template-columns:23px minmax(0,1fr) 23px;gap:3px}.pip-rail-arrow{width:23px!important;height:23px!important;min-width:23px!important}.pip-rail-arrow svg{width:14px;height:14px}.pip-queue-rail{gap:5px}.pip-next-card{flex-basis:91px;gap:3px;padding:6px 4px 5px;border-radius:10px}.pip-next-card[data-selected=true]{padding:5px 3px 4px}.pip-next-art-frame{width:54px;height:54px;padding:2px;border-radius:8px}.pip-next-cover{border-radius:6px}.pip-next-number{top:5px;left:5px;width:18px;height:18px;font-size:9px}.pip-next-title{font-size:9px}.pip-next-artist{font-size:8px}}@media(max-height:390px){.pip-card{padding:8px;gap:5px}.pip-current{grid-template-columns:76px minmax(0,1fr);gap:9px;padding-bottom:5px}.pip-cover{width:76px;height:76px}.pip-title,html[data-theme=apple] .pip-title{font-size:15px}.pip-artist{font-size:11px}.pip-progress{margin-top:5px}.pip-controls{margin-top:4px}.pip-queue-stage{grid-template-columns:20px minmax(0,1fr) 20px;gap:3px}.pip-rail-arrow{width:20px!important;height:20px!important;min-width:20px!important}.pip-next-card{flex-basis:84px}.pip-next-art-frame{width:46px;height:46px}}`;
      style.textContent += `.pip-card{gap:12px;padding:15px;border-radius:20px}.pip-current{grid-template-columns:150px minmax(0,1fr);gap:18px;padding:2px 2px 10px}.pip-cover{width:150px;height:150px;border-radius:16px}.pip-brand{font-size:9px;top:-2px}.pip-heading{padding-right:64px}.pip-title,html[data-theme=apple] .pip-title{font-size:25px;line-height:1.08}.pip-artist{margin-top:5px;font-size:19px}.pip-progress{height:5px;margin-top:11px}.pip-controls{gap:7px;margin-top:10px}.pip-time{font-size:13px}.pip-controls button{width:36px!important;height:36px!important;min-width:36px!important}.pip-controls .pip-play{width:48px!important;height:48px!important;min-width:48px!important}.pip-controls button svg{width:19px;height:19px}.pip-controls .pip-play svg{width:23px;height:23px}.pip-upnext-head{margin-bottom:7px}.pip-upnext-label{font-size:16px}.pip-queue-count{font-size:12px;margin-right:5px}.pip-queue-nav button{width:31px!important;height:31px!important;min-width:31px!important;border-radius:9px!important}.pip-queue-nav svg{width:17px;height:17px}.pip-queue-stage{grid-template-columns:34px minmax(0,1fr) 34px;gap:6px}.pip-rail-arrow{width:34px!important;height:34px!important;min-width:34px!important}.pip-rail-arrow svg{width:19px;height:19px}.pip-queue-rail{gap:9px;padding:0 2px 6px}.pip-next-card{flex-basis:132px;gap:5px;padding:9px 7px 8px;border-radius:15px}.pip-next-card[data-selected=true]{padding:8px 6px 7px}.pip-next-art-frame{width:82px;height:82px;padding:3px;border-radius:13px}.pip-next-cover{border-radius:9px}.pip-next-number{top:8px;left:8px;width:25px;height:25px;font-size:12px}.pip-next-copy{padding-top:1px}.pip-next-title{font-size:12px}.pip-next-artist{margin-top:2px;font-size:11px}.pip-empty{padding:18px 0;font-size:12px}`;
      pip.document.documentElement.dataset.theme = document.documentElement.dataset.theme === "apple" ? "apple" : "audiva";
      pip.document.head.append(style);
      pip.document.body.innerHTML = '<div id="audiva-pip-root"></div>';
      pip.addEventListener("pagehide", () => setPipWindow(current => current === pip ? null : current), { once: true });
      setPipWindow(pip);
    } catch {
      setQueueNotice("Impossible d’ouvrir le mini-player. Autorisez les fenêtres Picture-in-Picture du navigateur.");
    }
  }, []);
  useEffect(() => {
    if (!pipWindow) return;
    const syncTheme = event => { pipWindow.document.documentElement.dataset.theme = event.detail?.theme === "apple" ? "apple" : "audiva"; };
    window.addEventListener("audiva-theme-change", syncTheme);
    return () => window.removeEventListener("audiva-theme-change", syncTheme);
  }, [pipWindow]);
  useEffect(() => () => { try { pipWindow?.close(); } catch {} }, [pipWindow]);
  const [restorePosition, setRestorePosition] = useState(null);
  const restoreDragRef = useRef(null);
  const restoreSuppressClickRef = useRef(false);
  useEffect(() => {
    let frame = 0;
    try {
      const saved = JSON.parse(window.localStorage.getItem("audiva-player-restore-position") || "null");
      if (Number.isFinite(saved?.left) && Number.isFinite(saved?.top)) frame = requestAnimationFrame(() => {
        const element = document.querySelector(".audiva-player-restore");
        const maxLeft = Math.max(8, window.innerWidth - (element?.offsetWidth || 260) - 8);
        const maxTop = Math.max(8, window.innerHeight - (element?.offsetHeight || 52) - 8);
        const position = { left: Math.min(maxLeft, Math.max(8, saved.left)), top: Math.min(maxTop, Math.max(8, saved.top)) };
        setRestorePosition(position);
        try { window.localStorage.setItem("audiva-player-restore-position", JSON.stringify(position)); } catch {}
      });
    } catch {}
    return () => { if (frame) cancelAnimationFrame(frame); };
  }, []);
  useEffect(() => {
    if (!restorePosition) return;
    const keepVisible = () => {
      const element = document.querySelector(".audiva-player-restore");
      if (!element) return;
      const position = {
        left: Math.max(8, Math.min(window.innerWidth - element.offsetWidth - 8, restorePosition.left)),
        top: Math.max(8, Math.min(window.innerHeight - element.offsetHeight - 8, restorePosition.top)),
      };
      if (position.left !== restorePosition.left || position.top !== restorePosition.top) {
        setRestorePosition(position);
        try { window.localStorage.setItem("audiva-player-restore-position", JSON.stringify(position)); } catch {}
      }
    };
    window.addEventListener("resize", keepVisible);
    return () => window.removeEventListener("resize", keepVisible);
  }, [restorePosition]);
  useEffect(() => {
    const savedStyle = window.localStorage.getItem("audiva-player-style");
    if (savedStyle === "apple" || savedStyle === "audiva") setPlayerStyle(savedStyle);
  }, [setPlayerStyle]);
  const togglePlayerStyle = () => setPlayerStyle(playerStyle === "apple" ? "audiva" : "apple");
  const openSpotifyDevices = useCallback((event) => {
    const rect = event.currentTarget.getBoundingClientRect();
    setSpotifyDevicesAnchor({ left: rect.left, top: rect.top, right: rect.right, bottom: rect.bottom, width: rect.width, height: rect.height });
    setSpotifyDevicesOpen(true);
  }, []);
  const closeSpotifyDevices = useCallback(() => { setSpotifyDevicesOpen(false); setSpotifyDevicesAnchor(null); }, []);
  const selectSpotifyRemoteDevice = useCallback((deviceId, deviceName) => {
    setSpotifyRemoteDevice(deviceId);
    setRemoteSpotifyDeviceId(deviceId || null);
    useLecteurStore.setState({ resumePlayback: false });
    setQueueNotice(deviceId ? `Synchronisation de la session Spotify sur ${deviceName || "l’appareil choisi"}…` : "Session Spotify déconnectée.");
  }, []);
  const beginRestoreDrag = event => {
    if (event.pointerType === "mouse" && event.button !== 0) return;
    const rect = event.currentTarget.getBoundingClientRect();
    restoreDragRef.current = { pointerId: event.pointerId, startX: event.clientX, startY: event.clientY, offsetX: event.clientX - rect.left, offsetY: event.clientY - rect.top, moved: false, left: rect.left, top: rect.top };
    event.currentTarget.setPointerCapture?.(event.pointerId);
  };
  const moveRestoreDrag = event => {
    const drag = restoreDragRef.current;
    if (!drag || drag.pointerId !== event.pointerId) return;
    if (Math.abs(event.clientX - drag.startX) + Math.abs(event.clientY - drag.startY) > 5) drag.moved = true;
    if (!drag.moved) return;
    const element = event.currentTarget;
    const left = Math.max(8, Math.min(window.innerWidth - element.offsetWidth - 8, event.clientX - drag.offsetX));
    const top = Math.max(8, Math.min(window.innerHeight - element.offsetHeight - 8, event.clientY - drag.offsetY));
    drag.left = left; drag.top = top;
    setRestorePosition({ left, top });
  };
  const endRestoreDrag = event => {
    const drag = restoreDragRef.current;
    if (!drag || drag.pointerId !== event.pointerId) return;
    restoreDragRef.current = null;
    if (!drag.moved) return;
    const position = { left: drag.left, top: drag.top };
    setRestorePosition(position);
    restoreSuppressClickRef.current = true;
    try { window.localStorage.setItem("audiva-player-restore-position", JSON.stringify(position)); } catch {}
    window.setTimeout(() => { restoreSuppressClickRef.current = false; }, 300);
  };

  useEffect(() => {
    const audio = audioRef.current;
    if (audio && isLocalTrack(useLecteurStore.getState().currentTrack) && !transitionStartedRef.current) audio.volume = isMuted ? 0 : volume;
    if (transitionAudioRef.current && !transitionStartedRef.current) transitionAudioRef.current.volume = isMuted ? 0 : volume;
    if (transitionStartedRef.current && transitionAudioRef.current) {
      // The transition frame applies both gains; mute immediately without changing its curve.
      if (isMuted) { if (audio) audio.volume = 0; transitionAudioRef.current.volume = 0; }
    }
    const spotifyPlayer = spotifyPlayerRef.current;
    if (getSpotifyRemoteDeviceId() && currentTrack?.provider === "spotify") {
      if (remoteVolumeTimerRef.current) window.clearTimeout(remoteVolumeTimerRef.current);
      remoteVolumeTimerRef.current = window.setTimeout(() => setSpotifyRemoteVolume(isMuted ? 0 : volume), 250);
    } else if (spotifyPlayer) spotifyPlayer.setVolume(isMuted ? 0 : volume).catch(() => {});
  }, [isMuted, volume, spotifyReady, currentTrack?.provider, remoteSpotifyDeviceId]);

  const chooseAudioOutput = async () => {
    const audio = audioRef.current;
    const mediaDevices = navigator.mediaDevices;
    setOutputError("");
    try {
      if (!audio?.setSinkId || !mediaDevices?.selectAudioOutput) {
        const message = "La sélection de sortie Bluetooth n’est pas proposée par ce navigateur. Choisissez la sortie dans les réglages audio de l’appareil.";
        setOutputError(message);
        setQueueNotice(message);
        return;
      }
      const device = await mediaDevices.selectAudioOutput();
      await audio.setSinkId(device.deviceId);
      setOutputName(device.label || "Sortie audio sélectionnée");
      setQueueNotice(`Sortie audio : ${device.label || "appareil sélectionné"}`);
      try { window.localStorage.setItem("audiva-audio-output", device.deviceId); } catch {}
    } catch (error) {
      if (error?.name !== "NotAllowedError" && error?.name !== "AbortError") {
        const message = "Impossible de changer la sortie audio. Vérifiez les autorisations du navigateur.";
        setOutputError(message);
        setQueueNotice(message);
      }
    }
  };
  useEffect(() => {
    const audio = audioRef.current;
    let active = true;
    const savedId = (() => { try { return window.localStorage.getItem("audiva-audio-output"); } catch { return null; } })();
    const refreshName = async () => {
      const devices = await navigator.mediaDevices?.enumerateDevices?.().catch(() => []);
      const output = devices?.find(device => device.kind === "audiooutput" && device.deviceId === (savedId || "default"));
      if (active && output?.label && !/^default$/i.test(output.label)) setOutputName(output.label);
    };
    if (savedId && audio?.setSinkId) audio.setSinkId(savedId).then(refreshName).catch(() => { try { window.localStorage.removeItem("audiva-audio-output"); } catch {} });
    else refreshName();
    navigator.mediaDevices?.addEventListener?.("devicechange", refreshName);
    return () => { active = false; navigator.mediaDevices?.removeEventListener?.("devicechange", refreshName); };
  }, []);

  useEffect(() => {
    const remote = audioRef.current?.remote;
    if (castSdkReady || !remote?.watchAvailability) return;
    let active = true, watchId;
    const onAvailability = available => { if (active) setCastAvailable(Boolean(available)); };
    const onConnecting = () => { if (active) setCastState("connecting"); };
    const onConnect = () => { if (active) setCastState("connected"); };
    const onDisconnect = () => { if (active) setCastState("disconnected"); };
    remote.addEventListener("connecting", onConnecting);
    remote.addEventListener("connect", onConnect);
    remote.addEventListener("disconnect", onDisconnect);
    queueMicrotask(() => { if (active) setCastState(remote.state || "disconnected"); });
    remote.watchAvailability(onAvailability).then(id => {
      if (!active && remote.cancelWatchAvailability) Promise.resolve(remote.cancelWatchAvailability(id)).catch(() => {});
      else watchId = id;
    }).catch(() => { if (active) setCastAvailable(null); });
    return () => {
      active = false;
      remote.removeEventListener("connecting", onConnecting);
      remote.removeEventListener("connect", onConnect);
      remote.removeEventListener("disconnect", onDisconnect);
      if (watchId !== undefined && remote.cancelWatchAvailability) Promise.resolve(remote.cancelWatchAvailability(watchId)).catch(() => {});
    };
  }, [castSdkReady, currentTrack?.id, currentTrack?.streamUrl]);
  useEffect(() => {
    const media = audioRef.current;
    if (!media) return;
    const onAirPlayAvailability = event => setCastAvailable(event.availability === "available");
    const onAirPlayState = () => setCastState(media.webkitCurrentPlaybackTargetIsWireless ? "connected" : "disconnected");
    media.addEventListener("webkitplaybacktargetavailabilitychanged", onAirPlayAvailability);
    media.addEventListener("webkitcurrentplaybacktargetiswirelesschanged", onAirPlayState);
    return () => {
      media.removeEventListener("webkitplaybacktargetavailabilitychanged", onAirPlayAvailability);
      media.removeEventListener("webkitcurrentplaybacktargetiswirelesschanged", onAirPlayState);
    };
  }, []);

  useEffect(() => {
    const audio = audioRef.current;
    if (!audio) return;
    if (!isLocalTrack(currentTrack)) {
      audio.pause();
      return;
    }
    if (isPlaying) {
      const playPromise = audio.play();
      if (playPromise !== undefined) {
        playPromise.catch((error) => {
          if (error?.name !== "AbortError") { useLecteurStore.getState().pause(); setQueueNotice("Lecture impossible. Vérifiez la source audio puis réessayez."); }
        });
      }
    } else {
      audio.pause();
    }
  }, [isPlaying, currentTrack?.id, currentTrack?.streamUrl, currentTrack]);

  useEffect(() => {
    if (!currentTrack || isLocalTrack(currentTrack)) return;
    if (getSpotifyRemoteDeviceId() && currentTrack.provider === "spotify") return;
    let active = true;
    const controller = new AbortController();
    const spotifyPlayer = spotifyPlayerRef.current;
    if (!isPlaying) {
      spotifyPlayer?.pause().catch(() => {});
      return () => { active = false; };
    }
    if (!hasSpotifySession() || !spotifyHasStreamingScope()) {
      const needsAuthorization = hasSpotifySession();
      queueMicrotask(() => {
        if (!active) return;
        setSpotifyNeedsConnection(true);
        setQueueNotice(needsAuthorization ? "Votre autorisation de lecture a expiré. Reconnectez votre compte pour reprendre." : "Associez votre compte musical pour écouter ce titre dans Audiva.");
      });
      pause();
      return () => { active = false; };
    }
    if (!spotifySdkEnabled) {
      queueMicrotask(() => { if (active) setSpotifySdkEnabled(true); });
      return () => { active = false; };
    }
    if (!spotifyReady || !spotifyDeviceId || !spotifyPlayer) {
      setQueueNotice("");
      return () => { active = false; };
    }
    let playCommand = null;
    const launch = async () => {
      playCommand = { trackId: null, pending: true };
      spotifyPlayCommandRef.current = playCommand;
      try {
        let target = currentTrack;
        if (target.provider !== "spotify" || !target.providerId) {
          const query = [`track:${target.title}`, target.artist && `artist:${target.artist}`].filter(Boolean).join(" ");
          const matches = await searchSpotify(query, { type: "tracks" });
          if (!active) return;
          const wantedTitle = normalizeText(target.title || "");
          const wantedArtist = normalizeText(target.artist || "");
          target = matches.find(item => normalizeText(item.title || "") === wantedTitle && (!wantedArtist || normalizeText(item.artist || "").includes(wantedArtist)));
          if (!target) throw new Error(`Spotify n’a pas trouvé une correspondance exacte pour « ${currentTrack.title} ». Aucun autre titre ne sera lancé à sa place.`);
          const store = useLecteurStore.getState();
          const oldIndex = store.queue.findIndex((item) => item.id === currentTrack.id);
          const queue = oldIndex >= 0
            ? store.queue.map((item, index) => index === oldIndex ? target : item)
            : [target, ...store.queue];
          const currentIndex = oldIndex >= 0 ? oldIndex : 0;
          useLecteurStore.setState({
            currentTrack: target,
            queue,
            currentIndex,
            currentTime: 0,
            duration: target.duration || 0,
            recentTracks: [target, ...store.recentTracks.filter((item) => item.id !== target.id)].slice(0, 30),
          });
          return;
        }
        await spotifyPlayer.activateElement?.();
        if (!active) return;
        const expectedTrackId = String(target.providerId).replace(/^spotify:(?:track|tracks):/i, "");
        if (!expectedTrackId || expectedTrackId.includes(":")) throw new Error("Spotify n’a pas fourni l’identifiant exact du titre sélectionné.");
        playCommand.trackId = expectedTrackId;
        spotifyEndedTrackRef.current = null;
        spotifyEndProbeRef.current = { trackId: expectedTrackId, checkedAt: 0 };
        const trackUri = `spotify:track:${expectedTrackId}`;
        const startPositionMs = Math.max(0, Math.floor((Number(useLecteurStore.getState().currentTime) || 0) * 1000));
        // Make Audiva the active Connect device before issuing the track command.
        // Without the transfer Spotify can accept the request while another device
        // remains active, which leaves the SDK and Audiva showing different songs.
        await spotifyRequest("me/player", {
          method: "PUT",
          body: { device_ids: [spotifyDeviceId], play: false },
          signal: controller.signal,
        });
        if (!active) return;
        const playExactTrack = () => spotifyRequest(`me/player/play?device_id=${encodeURIComponent(spotifyDeviceId)}`, {
          method: "PUT",
          body: { uris: [trackUri], position_ms: startPositionMs },
          signal: controller.signal,
        });
        await playExactTrack();
        let actualTrackId = "";
        let confirmedState = null;
        for (let attempt = 0; attempt < 6 && active; attempt += 1) {
          await new Promise(resolve => window.setTimeout(resolve, 350));
          const actualState = await spotifyPlayer.getCurrentState();
          actualTrackId = actualState?.track_window?.current_track?.id || "";
          if (actualTrackId === expectedTrackId && actualState && !actualState.paused) { confirmedState = actualState; break; }
        }
        if (active && (!confirmedState || actualTrackId !== expectedTrackId)) {
          await playExactTrack();
          await new Promise(resolve => window.setTimeout(resolve, 500));
          confirmedState = await spotifyPlayer.getCurrentState();
          actualTrackId = confirmedState?.track_window?.current_track?.id || "";
        }
        if (active && (actualTrackId !== expectedTrackId || !confirmedState || confirmedState.paused)) {
          await spotifyRequest(`me/player/pause?device_id=${encodeURIComponent(spotifyDeviceId)}`, { method: "PUT", signal: controller.signal }).catch(() => {});
          throw new Error(actualTrackId
            ? `Spotify n’a pas démarré « ${target.title} » correctement. Appuyez sur Lecture pour réessayer.`
            : `Spotify n’a pas confirmé la lecture exacte de « ${target.title} ». La lecture a été arrêtée pour éviter un titre inattendu.`);
        }
        if (confirmedState) {
          playCommand.pending = false;
          playCommand.confirmedAt = Date.now();
          const position = Math.max(0, confirmedState.position || 0) / 1000;
          const duration = Math.max(0, confirmedState.duration || 0) / 1000;
          const startedAt = Date.now();
          spotifyClock.current = { position, wall: startedAt, duration, trackId: expectedTrackId, playing: true, lastUiUpdate: startedAt, lastStateProbeAt: startedAt };
          useLecteurStore.setState({ currentTime: position, duration: duration || useLecteurStore.getState().duration, isPlaying: true });
        }
        if (active) setQueueNotice("");
      } catch (error) {
        if (!active) return;
        playCommand.pending = false;
        pause();
        setQueueNotice(error?.message || "Impossible de lire ce titre pour le moment.");
      }
    };
    launch();
    return () => { active = false; controller.abort(); if (playCommand && spotifyPlayCommandRef.current === playCommand) playCommand.pending = false; };
  }, [isPlaying, currentTrack, pause, spotifySdkEnabled, spotifyReady, spotifyDeviceId]);

  useEffect(() => useLecteurStore.subscribe((state, previous) => {
    if ((state.isPlaying && !previous.isPlaying) || state.currentTrack !== previous.currentTrack) {
      useUiStore.getState().setPlayerVisible(true);
    }
    const audio = audioRef.current;
    if (state.currentTrack?.id === previous.currentTrack?.id && state.currentTime !== previous.currentTime && Math.abs(state.currentTime - previous.currentTime) > 1) {
      if (isLocalTrack(state.currentTrack) && audio && Number.isFinite(audio.duration) && Math.abs(audio.currentTime - state.currentTime) > 1) {
        audio.currentTime = state.currentTime;
        if (state.isPlaying && audio.paused) audio.play().catch(() => {});
      }
    }
  }), []);
  useEffect(() => {
    const showQueue = () => { useUiStore.getState().setPlayerVisible(true); useLecteurStore.setState({ queueOpen: true, lyricsOpen: false }); };
    window.addEventListener('audiva-track-drag', showQueue);
    return () => window.removeEventListener('audiva-track-drag', showQueue);
  }, []);
  useEffect(() => { if (currentTrack) prefetchLyrics([currentTrack]); }, [currentTrack]);
  const publicRoute = pathname === "/" || pathname.startsWith("/authentification");
  const dropTrack = event => { const item = takeTrackDrop(event); if (item) { useLecteurStore.getState().addToQueue(item); setQueueTab('queue'); notifyQueue(`${item.title} ajouté à la file`); } };
  const isLecteurPage = pathname === "/lecteur";
  const track = currentTrack || { title: "Aucun titre", artist: "Choisissez votre musique" };
  const hasPlayerContent = clientReady && Boolean(currentTrack || promoPlaying);
  const cover = getTrackCover(track) || "/placeholders/audio-cover.svg";
  const isLocalVideoTrack = isLocalTrack(track) && (track.mediaType === "video" || track.fileInfo?.type?.startsWith("video/") || /\.mp4$/i.test(track.fileInfo?.name || ""));

  const controlClass = "flex h-9 w-9 items-center justify-center rounded-full text-[#c9d3e8] transition duration-150 hover:scale-110 hover:bg-white/10 hover:text-white active:scale-90 disabled:cursor-not-allowed disabled:opacity-35";
  const notifyQueue = (message) => { setQueueNotice(message); window.setTimeout(() => setQueueNotice(""), 2200); };
  const chooseCastDevice = async () => {
    const media = audioRef.current;
    if (typeof media?.webkitShowPlaybackTargetPicker === "function") {
      media.webkitShowPlaybackTargetPicker();
      return;
    }
    const castContext = castContextRef.current;
    if (castContext) {
      try {
        await castContext.requestSession();
        setCastState("connected");
        if (track?.streamUrl?.startsWith("blob:")) setQueueNotice("Écran connecté. Ce fichier importé reste stocké sur cet appareil et ne peut pas être chargé directement sur l’écran.");
        else setQueueNotice("Écran connecté.");
      } catch (error) {
        const code = String(error?.code || error?.message || error).toLowerCase();
        if (code.includes("cancel")) return;
        if (code.includes("receiver_unavailable") || castAvailable === false) setQueueNotice("Aucun écran Google Cast détecté. Vérifiez qu’il est allumé et sur le même réseau Wi-Fi.");
        else setQueueNotice("Le sélecteur Google Cast n’a pas pu s’ouvrir. Vérifiez Chrome/Edge, HTTPS et le réseau Wi-Fi.");
      }
      return;
    }
    const remote = audioRef.current?.remote;
    if (!remote?.prompt) {
      setQueueNotice("La diffusion d’écran n’est pas prise en charge par ce navigateur. Essayez Chrome ou Edge et vérifiez que l’écran est sur le même réseau.");
      return;
    }
    if (!track?.streamUrl) {
      setQueueNotice("Choisissez un titre lisible dans Audiva avant de rechercher un écran.");
      return;
    }
    try {
      await remote.prompt();
      setCastState(remote.state || "connecting");
      if (remote.state === "connected") setQueueNotice("Lecture diffusée sur l’écran sélectionné.");
    } catch (error) {
      if (error?.name === "NotFoundError") setQueueNotice("Aucun écran compatible détecté. Vérifiez qu’il est allumé et connecté au même réseau Wi-Fi.");
      else if (error?.name === "NotSupportedError") setQueueNotice("Cette source ne peut pas être diffusée par le navigateur. Les fichiers locaux peuvent rester limités à cet appareil.");
      else if (error?.name !== "NotAllowedError" && error?.name !== "AbortError") setQueueNotice(error?.message || "Impossible de démarrer la diffusion.");
    }
  };
  const castTitle = castState === "connected" ? "Diffusion active · gérer ou déconnecter" : castAvailable === false ? "Aucun écran détecté · rechercher à nouveau" : "Rechercher un écran ou une enceinte compatible";
  const initializeCastSdk = useCallback(() => {
    const framework = window.cast?.framework;
    const chromeCast = window.chrome?.cast;
    if (!framework || !chromeCast) return false;
    const context = framework.CastContext.getInstance();
    if (!castContextRef.current) {
      context.setOptions({
        receiverApplicationId: chromeCast.media.DEFAULT_MEDIA_RECEIVER_APP_ID,
        autoJoinPolicy: chromeCast.AutoJoinPolicy.ORIGIN_SCOPED,
      });
      const onCastState = event => {
        const state = event.castState;
        setCastAvailable(state !== framework.CastState.NO_DEVICES_AVAILABLE);
        setCastState(state === framework.CastState.CONNECTED ? "connected" : state === framework.CastState.CONNECTING ? "connecting" : "disconnected");
      };
      const onSessionState = event => {
        setCastState(event.sessionState === framework.SessionState.SESSION_STARTED || event.sessionState === framework.SessionState.SESSION_RESUMED ? "connected" : event.sessionState === framework.SessionState.SESSION_STARTING ? "connecting" : "disconnected");
      };
      context.addEventListener(framework.CastContextEventType.CAST_STATE_CHANGED, onCastState);
      context.addEventListener(framework.CastContextEventType.SESSION_STATE_CHANGED, onSessionState);
      castListenersRef.current = { context, onCastState, onSessionState };
      castContextRef.current = context;
    }
    setCastSdkReady(true);
    setCastState(context.getCastState() === framework.CastState.CONNECTED ? "connected" : "disconnected");
    setCastAvailable(context.getCastState() !== framework.CastState.NO_DEVICES_AVAILABLE);
    return true;
  }, []);
  useEffect(() => {
    const previousCallback = window.__onGCastApiAvailable;
    let active = true;
    const onCastApiAvailable = available => { if (available) initializeCastSdk(); };
    window.__onGCastApiAvailable = onCastApiAvailable;
    if (window.cast?.framework) queueMicrotask(() => { if (active) initializeCastSdk(); });
    return () => {
      active = false;
      if (window.__onGCastApiAvailable === onCastApiAvailable) window.__onGCastApiAvailable = previousCallback;
      const listeners = castListenersRef.current;
      if (listeners) {
        listeners.context.removeEventListener(window.cast.framework.CastContextEventType.CAST_STATE_CHANGED, listeners.onCastState);
        listeners.context.removeEventListener(window.cast.framework.CastContextEventType.SESSION_STATE_CHANGED, listeners.onSessionState);
      }
      castContextRef.current = null;
      castListenersRef.current = null;
    };
  }, [initializeCastSdk]);
  useEffect(() => {
    const requestCast = () => { chooseCastDevice(); };
    window.addEventListener("audiva-cast-request", requestCast);
    return () => window.removeEventListener("audiva-cast-request", requestCast);
  }, [chooseCastDevice]);

  return <><audio ref={promoAudioRef} src="/voix/voice_preview_elisa%20-%20dynamic%20french.mp3" preload="auto" onLoadedMetadata={event => { const duration = Number.isFinite(event.currentTarget.duration) ? event.currentTarget.duration : 0; setPromoDuration(duration); updatePromoPlayback({ duration }); }} onTimeUpdate={event => { const currentTime = event.currentTarget.currentTime || 0; setPromoTime(currentTime); updatePromoPlayback({ currentTime, duration: Number.isFinite(event.currentTarget.duration) ? event.currentTarget.duration : 0 }); }} onEnded={finishPromo} onError={finishPromo} aria-label="Publicité audio Audiva" />{!publicRoute && <Script src="https://www.gstatic.com/cv/js/sender/v1/cast_sender.js?loadCastFramework=1" strategy="afterInteractive" onReady={initializeCastSdk} onError={() => setCastSdkReady(false)} />}{spotifySdkEnabled && <Script src="https://sdk.scdn.co/spotify-player.js" strategy="afterInteractive" onReady={initializeSpotifySdk} onError={() => setQueueNotice("Le lecteur intégré n’a pas pu être chargé.")} />}<video data-audiva-media playsInline x-webkit-airplay="allow" ref={audioRef} className="audiva-persistent-media" style={videoRect && isLocalVideoTrack ? {position:"fixed",...videoRect,zIndex:20,objectFit:"contain",background:"#040609",borderRadius:videoRect.borderRadius} : {position:"fixed",width:1,height:1,opacity:0,pointerEvents:"none"}} src={isLocalTrack(track) ? track.streamUrl : undefined} preload={isLocalTrack(track) ? (isLocalVideoTrack ? "metadata" : "auto") : "none"} onPlaying={() => { const handoff = transitionHandoffRef.current; if (handoff?.id === track?.id) { handoff.element?.pause(); handoff.element?.removeAttribute("src"); handoff.element?.load(); transitionHandoffRef.current = null; } useIntelligenceStore.getState().start(track,audioRef.current?.currentTime || 0); }} onTimeUpdate={handleAudioTimeUpdate} onSeeking={() => { listened.current.wall = 0; if (transitionStartedRef.current) cancelAutoMix(); }} onPause={() => { listened.current.wall = 0; }} onWaiting={() => { listened.current.wall = 0; }} onLoadedMetadata={(event) => { const audio = event.currentTarget; setQueueNotice(""); setDuration(audio.duration); const handoff = transitionHandoffRef.current; if (handoff?.id === track?.id) { audio.currentTime = Math.min(handoff.time, Number.isFinite(audio.duration) ? audio.duration : handoff.time); return; } const savedTime = useLecteurStore.getState().currentTime; if (savedTime > 0) audio.currentTime = Math.min(savedTime, Number.isFinite(audio.duration) ? audio.duration : savedTime); }} onError={() => { if (isLocalTrack(track) && track.streamUrl) { transitionHandoffRef.current?.element?.pause(); transitionHandoffRef.current = null; pause(); } }} onEnded={handleLocalMediaEnded} />
    {!publicRoute && hasPlayerContent && !playerVisible && <button className="audiva-player-restore" style={restorePosition ? { left: restorePosition.left, top: restorePosition.top, right: "auto", bottom: "auto" } : undefined} onPointerDown={beginRestoreDrag} onPointerMove={moveRestoreDrag} onPointerUp={endRestoreDrag} onPointerCancel={endRestoreDrag} onClick={() => { if (restoreSuppressClickRef.current) { restoreSuppressClickRef.current = false; return; } setPlayerVisible(true); }} aria-label="Afficher le lecteur · faire glisser pour déplacer">♫ <span>{track.title}</span> ↑</button>}
    {!publicRoute && hasPlayerContent && playerVisible && <>
    {queueNotice && !queueOpen && <div role="status" className={`audiva-player-notice fixed bottom-24 right-3 z-[80] flex max-w-[min(480px,calc(100vw-24px))] items-center justify-between gap-3 rounded-2xl border border-[#76eee9]/30 bg-[#112139] px-4 py-3 text-sm font-semibold text-[#c8fffb] shadow-xl sm:right-5 ${playerStyle === "apple" ? "audiva-player-notice--apple" : ""}`}><span>{queueNotice}{spotifyNeedsConnection && <button type="button" className="ml-3 font-bold text-[#a6f6ef] underline underline-offset-2" onClick={() => connectSpotify({ returnTo: `${pathname}${window.location.search}`, resumePlayback: true }).catch((error) => setQueueNotice(error.message))}>Réassocier mon compte</button>}</span><button type="button" onClick={() => setQueueNotice("")} aria-label="Fermer le message du lecteur" className="grid h-7 w-7 shrink-0 place-items-center rounded-full hover:bg-white/10"><HugeiconsIcon icon={Cancel01Icon} size={16}/></button></div>}
    {lyricsOpen && <aside className="audiva-lyrics-overlay fixed bottom-[88px] sm:bottom-[96px] left-0 right-0 top-[72px] z-40 overflow-hidden bg-[#07132b] text-[#eff4ff] lg:left-64"><div className="audiva-lyrics-overlay-backdrop absolute inset-0 bg-[radial-gradient(circle_at_72%_10%,rgba(80,128,255,.28),transparent_32%),linear-gradient(135deg,#071120,#0b1730_58%,#060b18)]" /><div className="relative grid h-full grid-cols-1 lg:grid-cols-[minmax(0,1fr)_360px]"><section className="audiva-lyrics-overlay-main min-w-0 overflow-y-auto px-5 py-8 sm:px-10 lg:px-14"><div className="mx-auto max-w-4xl"><div className="flex items-start justify-between gap-5"><div><p className="text-xs font-bold uppercase tracking-[.16em] text-[#a6f6ef]">Paroles synchronisées</p><p className="mt-2 text-sm font-semibold text-[#c3d0e8]">{track.title} · {track.artist}</p></div><button onClick={toggleLyrics} className={`${controlClass} border border-white/10 bg-[#07101e]`} aria-label="Fermer les paroles"><HugeiconsIcon icon={Cancel01Icon} size={20} /></button></div><LyricsPanel track={track}/></div></section><aside className="audiva-lyrics-overlay-side hidden h-full overflow-y-auto border-l border-white/[.08] bg-[#08101d] p-4 lg:block"><p className="text-xs font-bold uppercase tracking-[.14em] text-[#a6f6ef]">Lecture en cours</p><PochetteImage unoptimized src={cover} alt="" width={480} height={480} className="mt-4 aspect-square w-full object-cover rounded-2xl" /><p className="mt-4 text-lg font-black">{track.title}</p><p className="mt-1 text-sm text-[#aebbd7]">{track.artist}</p></aside></div></aside>}
    {queueOpen && <aside onDragOver={acceptTrackDrag} onDrop={dropTrack} role="dialog" aria-label="File d&apos;attente" className="audiva-queue fixed bottom-[160px] sm:bottom-[120px] right-3 top-[84px] z-50 flex w-[min(420px,calc(100vw-24px))] flex-col border border-white/10 bg-[#101626]/90 backdrop-blur-2xl rounded-3xl shadow-[-16px_0_45px_rgba(0,0,0,.38)] animate-in slide-in-from-right-5 duration-200">
      <header className="flex shrink-0 items-center justify-between border-b border-white/8 px-5 pt-5">
        <div className="flex h-10 items-start gap-6">
          <button type="button" onClick={() => setQueueTab("queue")} className={`h-full border-b-2 text-sm font-extrabold transition ${queueTab === "queue" ? "border-[#a6f6ef] text-white" : "border-transparent text-white/50 hover:text-white"}`}>File d&apos;attente</button>
          <button type="button" onClick={() => setQueueTab("recent")} className={`h-full border-b-2 text-sm font-extrabold transition ${queueTab === "recent" ? "border-[#a6f6ef] text-white" : "border-transparent text-white/50 hover:text-white"}`}>Écoutés récemment</button>
        </div>
        <button type="button" onClick={toggleQueue} className={controlClass} aria-label="Fermer la file"><HugeiconsIcon icon={Cancel01Icon} size={20} strokeWidth={2.4} /></button>
      </header>
      <p className="audiva-queue-drop">Déposez vos titres ici pour les écouter ensuite</p>
      {queueTab === "queue" ? <QueueList queue={queue} currentIndex={currentIndex} currentTrack={track} upNextQueue={upNextQueue} queueSourceName={queueSourceName} onPlay={(item) => { setCurrentTrack(item); play(); }} onRemove={removeFromQueue} onRemoveUpNext={removeUpNext} onMove={moveQueueItem} onMoveUpNext={moveUpNext} onPlayNext={playNext} onLike={toggleLike} onLyrics={(item) => { setCurrentTrack(item); if (!lyricsOpen) toggleLyrics(); }} onNavigate={(query) => router.push(`/recherche?q=${encodeURIComponent(query)}`)} onNotice={notifyQueue} /> : <RecentList tracks={recentTracks} onPlay={(item) => { setCurrentTrack(item); play(); }} />}
      {queueNotice ? <div role="status" className={`audiva-queue-notice absolute bottom-5 left-5 right-5 flex items-center justify-between gap-3 border border-[#a6f6ef]/30 bg-[#14263a] px-3 py-2 text-xs font-semibold text-[#bffcf8] shadow-xl ${playerStyle === "apple" ? "audiva-queue-notice--apple" : ""}`}><span>{queueNotice}</span><button type="button" onClick={() => setQueueNotice("")} aria-label="Fermer le message du lecteur" className="grid h-7 w-7 shrink-0 place-items-center rounded-full hover:bg-white/10"><HugeiconsIcon icon={Cancel01Icon} size={16}/></button></div> : null}
    </aside>}
    {isLecteurPage ? null : (
    <footer onDragOver={acceptTrackDrag} onDrop={dropTrack} className={`audiva-player ${playerStyle === "apple" ? "audiva-player--apple" : ""} fixed z-50 px-4 sm:px-6 py-3 text-white`}>
      {/* Desktop / Tablet layout */}
      <div className="hidden sm:flex items-center justify-between gap-6 lg:gap-8">
        {/* Left: Track Info */}
        <div className="flex min-w-0 items-center gap-3 sm:w-[260px] lg:w-[280px] shrink-0">
          <Link href="/lecteur" className="group relative h-13 w-13 shrink-0 overflow-hidden rounded-2xl border border-white/10 shadow-md">
            <PochetteImage unoptimized src={promoPlaying ? "/hero-tendances.jpg" : cover} alt={promoPlaying ? "Pochette du message audio Audiva" : track.title} fill sizes="56px" className="object-cover transition duration-300 group-hover:scale-105" />
          </Link>
          <div className="min-w-0 flex-1">
            <Link href="/lecteur" className="block truncate text-sm font-bold text-white tracking-tight hover:underline">
              {promoPlaying ? "Audiva — votre univers musical" : track.title}
            </Link>
            <p className="truncate text-xs font-medium text-[#8c8d99] mt-0.5">
              {promoPlaying ? "Publicité · Audiva" : track.artist}
            </p>
          </div>
          {!promoPlaying && <button
            type="button"
            onClick={() => toggleLike()}
            aria-label="Ajouter aux favoris"
            className={`flex h-8 w-8 items-center justify-center rounded-full transition hover:scale-110 active:scale-95 ${
              likedTrackIds.includes(track.id) ? "text-[#a6f6ef]" : "text-[#8c8d99] hover:text-white"
            }`}
          >
            <HugeiconsIcon icon={FavouriteIcon} size={18} fill={likedTrackIds.includes(track.id) ? "currentColor" : "none"} />
          </button>}
        </div>

        {/* Center: Controls on Top + Inline Progress Slider with Timestamps on Bottom */}
        <div className="flex flex-1 min-w-0 flex-col items-center justify-center gap-1.5 max-w-[720px] mx-auto py-0.5">
          {/* Controls Row */}
          <div className="flex items-center justify-center gap-6 text-[#8c8d99]">
            <button
              type="button"
              onClick={toggleShuffle}
              disabled={promoPlaying}
              aria-pressed={isShuffled}
              className={`flex h-8 w-8 items-center justify-center rounded-full transition hover:text-white active:scale-95 ${
                isShuffled ? "text-[#a6f6ef]" : "text-[#8c8d99]"
              }`}
              title="Aléatoire"
            >
              <HugeiconsIcon icon={ShuffleIcon} size={18} strokeWidth={2} />
            </button>

            <button
              type="button"
              onClick={previousTrack}
              disabled={promoPlaying}
              className="flex h-8 w-8 items-center justify-center rounded-full text-[#b2b2be] transition hover:text-white hover:scale-110 active:scale-90"
              aria-label="Titre précédent"
            >
              <HugeiconsIcon icon={PreviousIcon} size={20} strokeWidth={2} />
            </button>

            {/* Custom squircle Play/Pause button from design */}
            <button
              type="button"
              onClick={promoPlaying ? undefined : isPlaying ? pause : play}
              disabled={promoPlaying}
              aria-label={promoPlaying ? "Message audio Audiva en cours" : isPlaying ? "Pause" : "Lire"}
              className="audiva-player-play-toggle group relative flex h-11 w-11 items-center justify-center rounded-2xl bg-[#76eee9] text-[#071523] border border-[#a6f6ef]/45 shadow-[0_4px_16px_rgba(0,0,0,0.25)] transition duration-200 active:scale-95"
              style={{ backgroundColor: "#76eee9", color: "#071523", borderColor: "#a6f6ef" }}
            >
              {isPlaying || promoPlaying ? (
                <span className="flex items-center justify-center gap-1.5">
                  <span aria-hidden="true" className="rounded-full" style={{ width: 4, height: 17, flex: "0 0 4px", backgroundColor: "#071523" }} />
                  <span aria-hidden="true" className="rounded-full" style={{ width: 4, height: 17, flex: "0 0 4px", backgroundColor: "#071523" }} />
                </span>
              ) : (
                <HugeiconsIcon icon={PlayIcon} size={20} fill="#071523" className="ml-0.5 text-[#071523]" style={{ color: "#071523", fill: "#071523" }} />
              )}
            </button>

            <button
              type="button"
              onClick={nextTrack}
              disabled={promoPlaying}
              className="flex h-8 w-8 items-center justify-center rounded-full text-[#b2b2be] transition hover:text-white hover:scale-110 active:scale-90"
              aria-label="Titre suivant"
            >
              <HugeiconsIcon icon={NextIcon} size={20} strokeWidth={2} />
            </button>

            <button
              type="button"
              onClick={cycleRepeatMode}
              disabled={promoPlaying}
              aria-label={`Répétition : ${repeatMode}`}
              className={`relative flex h-8 w-8 items-center justify-center rounded-full transition hover:text-white active:scale-95 ${
                repeatMode !== "off" ? "text-[#a6f6ef]" : "text-[#8c8d99]"
              }`}
              title={`Répétition : ${repeatMode}`}
            >
              <HugeiconsIcon icon={RepeatIcon} size={18} strokeWidth={2} />
              {repeatMode === "track" && <span className="absolute -right-0.5 top-0.5 text-[9px] font-bold">1</span>}
            </button>
          </div>

          {/* Progress Row: [ 0:32 ] [================== ElasticSlider ==================] [ -2:27 ] */}
          <PlayerProgress audioRef={audioRef} currentTimeOverride={promoPlaying ? promoTime : null} durationOverride={promoPlaying ? promoDuration : null} disabled={promoPlaying} />
        </div>

        {/* Right: Volume & Utilities */}
        <div className="flex items-center justify-end gap-3 sm:w-[260px] lg:w-[280px] shrink-0 text-[#8c8d99]">
          <button type="button" onClick={openMiniPlayer} className="grid h-8 w-8 shrink-0 place-items-center rounded-full text-white/75 transition hover:bg-white/10 hover:text-[#c8dcff] focus-visible:outline focus-visible:outline-2 focus-visible:outline-[#b8d1f7]" aria-label="Ouvrir le mini-player flottant" title="Ouvrir le mini-player flottant"><HugeiconsIcon icon={PictureInPicture01Icon} size={19} strokeWidth={1.9} /></button>
          <div className="flex items-center gap-2">
            <button
              type="button"
              onClick={toggleMute}
              className="flex h-8 w-8 items-center justify-center rounded-full text-[#8c8d99] hover:text-white transition active:scale-90"
              aria-label={isMuted ? "Réactiver le son" : "Couper le son"}
            >
              <HugeiconsIcon icon={isMuted ? VolumeMute01Icon : VolumeLowIcon} size={18} strokeWidth={1.8} />
            </button>
            <div className="w-20 lg:w-28">
              <ElasticSlider
                ariaLabel="Volume"
                value={isMuted ? 0 : volume}
                startingValue={0}
                maxValue={1}
                stepSize={0.01}
                leftIcon={null}
                rightIcon={null}
                valuePosition="bubble"
                formatValue={(value) => `${Math.round(value * 100)}%`}
                jumpToClick
                thumb
                thickness={4}
                activeThickness={7}
                rangeColor="#76eee9"
                trackColor="rgba(255, 255, 255, 0.14)"
                className="w-full"
                style={{ width: "100%" }}
                onChange={(val) => setVolume(val)}
              />
            </div>
            <span className="w-9 text-right text-[10px] font-semibold tabular-nums text-[#91a0bd]">{Math.round((isMuted ? 0 : volume) * 100)}%</span>
            <button
              type="button"
              onClick={() => setVolume(1)}
              className="flex h-8 w-8 items-center justify-center rounded-full text-[#8c8d99] hover:text-white transition active:scale-90"
              aria-label="Volume maximum"
            >
              <HugeiconsIcon icon={VolumeHighIcon} size={18} strokeWidth={1.8} />
            </button>
          </div>

          <div className="h-5 w-[1px] bg-white/10 mx-1" />

          <button
            type="button"
            onClick={toggleLyrics}
            aria-pressed={lyricsOpen}
            className={`audiva-player-inline-tool flex h-8 w-8 items-center justify-center rounded-full transition hover:text-white active:scale-90 ${
              lyricsOpen ? "bg-white/10 text-[#a6f6ef]" : "hover:bg-white/5"
            }`}
            aria-label="Afficher les paroles"
            title="Paroles"
          >
            <HugeiconsIcon icon={Mic01Icon} size={18} strokeWidth={2} />
          </button>

          <button type="button" onClick={openSpotifyDevices} aria-expanded={spotifyDevicesOpen} className={`audiva-player-inline-tool flex h-8 w-8 items-center justify-center rounded-full transition hover:text-white active:scale-90 ${spotifyDevicesOpen ? "bg-white/10 text-[#a6f6ef]" : "hover:bg-white/5"}`} aria-label="Afficher les appareils Spotify Connect" title="Appareils Spotify Connect"><HugeiconsIcon icon={DeviceAccessIcon} size={18} strokeWidth={2} /></button>

          <button
            type="button"
            onClick={toggleQueue}
            aria-pressed={queueOpen}
            className={`flex h-8 w-8 items-center justify-center rounded-full transition hover:text-white active:scale-90 ${
              queueOpen ? "bg-white/10 text-[#a6f6ef]" : "hover:bg-white/5"
            }`}
            aria-label="File d’attente"
            title="File d'attente"
          >
            <HugeiconsIcon icon={Queue01Icon} size={18} strokeWidth={2} />
          </button>

          <button
            type="button"
            onClick={() => setPlayerVisible(false)}
            aria-label="Fermer le lecteur"
            title="Fermer le lecteur"
            className="flex h-8 w-8 items-center justify-center rounded-full text-[#8c8d99] transition hover:bg-rose-400/15 hover:text-rose-300 active:scale-90"
          >
            <HugeiconsIcon icon={Cancel01Icon} size={17} strokeWidth={2.2} />
          </button>
        </div>
      </div>

      {/* Mobile layout */}
      <div className="sm:hidden flex flex-col gap-2">
        <PlayerProgress audioRef={audioRef} mobile currentTimeOverride={promoPlaying ? promoTime : null} durationOverride={promoPlaying ? promoDuration : null} disabled={promoPlaying} />

        <div className="flex items-center gap-3 px-1 text-[#91a0bd]" aria-label="Volume mobile">
          <button type="button" onClick={openMiniPlayer} className="grid h-8 w-8 shrink-0 place-items-center rounded-full text-white/75 transition hover:bg-white/10 hover:text-[#c8dcff] focus-visible:outline focus-visible:outline-2 focus-visible:outline-[#b8d1f7]" aria-label="Ouvrir le mini-player flottant" title="Ouvrir le mini-player flottant"><HugeiconsIcon icon={PictureInPicture01Icon} size={19} strokeWidth={1.9} /></button>
          <button type="button" onClick={toggleMute} className="grid h-8 w-8 shrink-0 place-items-center rounded-full hover:bg-white/10" aria-label={isMuted ? "Réactiver le son" : "Couper le son"}><HugeiconsIcon icon={isMuted ? VolumeMute01Icon : VolumeLowIcon} size={17} /></button>
          <ElasticSlider ariaLabel="Volume" value={isMuted ? 0 : volume} startingValue={0} maxValue={1} stepSize={0.01} leftIcon={null} rightIcon={null} valuePosition="bubble" formatValue={(value) => `${Math.round(value * 100)}%`} jumpToClick thumb thickness={4} activeThickness={7} rangeColor="#76eee9" trackColor="rgba(255,255,255,.14)" className="w-full" style={{ width: "100%" }} onChange={setVolume} />
          <span className="w-9 shrink-0 text-right text-[10px] font-semibold tabular-nums">{Math.round((isMuted ? 0 : volume) * 100)}%</span>
          <button type="button" onClick={openSpotifyDevices} aria-expanded={spotifyDevicesOpen} className="audiva-spotify-devices-button audiva-spotify-devices-button--mobile" aria-label="Afficher les appareils Spotify Connect" title="Appareils Spotify Connect"><HugeiconsIcon icon={DeviceAccessIcon} size={18}/></button>
          <button type="button" onClick={chooseCastDevice} className={`audiva-cast-button audiva-cast-button--mobile ${castState === "connected" ? "audiva-cast-button--connected" : ""}`} aria-label={castTitle} aria-pressed={castState === "connected"} title={castTitle}><HugeiconsIcon icon={CastIcon} size={18}/></button>
          <button type="button" onClick={chooseAudioOutput} className={`audiva-output-button audiva-output-button--mobile ${outputName && bluetoothOutputPattern.test(outputName) ? "audiva-output-button--connected" : ""}`} aria-label={outputError || (outputName ? `Sortie audio : ${outputName}. Cliquer pour changer` : "Choisir une sortie audio ou Bluetooth")} title={outputError || outputName || "Choisir une sortie audio / Bluetooth"}><HugeiconsIcon icon={outputName && bluetoothOutputPattern.test(outputName) ? BluetoothIcon : BluetoothNotConnectedIcon} size={18} />{outputName && <span>{outputName}</span>}</button>
        </div>

        <div className="flex items-center justify-between gap-2">
          <Link href="/lecteur" className="flex items-center gap-2.5 min-w-0 flex-1">
            <div className="audiva-player-mobile-cover relative h-11 w-11 shrink-0 overflow-hidden rounded-xl border border-white/10 shadow-sm">
              <PochetteImage unoptimized src={promoPlaying ? "/hero-tendances.jpg" : cover} alt={promoPlaying ? "Pochette du message audio Audiva" : track.title} fill sizes="44px" className="object-cover" />
            </div>
            <div className="min-w-0 flex-1">
              <p className="truncate text-xs font-bold text-white">{promoPlaying ? "Audiva — votre univers musical" : track.title}</p>
              <p className="truncate text-[11px] font-medium text-[#8c8d99]">{promoPlaying ? "Publicité · Audiva" : track.artist}</p>
            </div>
          </Link>

          <div className="flex items-center gap-1.5 shrink-0">
            <button
              type="button"
              onClick={previousTrack}
              disabled={promoPlaying}
              className="flex h-8 w-8 items-center justify-center text-[#b2b2be] active:scale-90"
              aria-label="Titre précédent"
            >
              <HugeiconsIcon icon={PreviousIcon} size={18} strokeWidth={2} />
            </button>

            <button
              type="button"
              onClick={promoPlaying ? undefined : isPlaying ? pause : play}
              disabled={promoPlaying}
              aria-label={promoPlaying ? "Message audio Audiva en cours" : isPlaying ? "Pause" : "Lire"}
              className="audiva-player-play-toggle flex h-10 w-10 items-center justify-center rounded-2xl bg-[#76eee9] text-[#071523] border border-[#a6f6ef]/45 shadow-[0_4px_12px_rgba(0,0,0,0.25)] active:scale-95"
              style={{ backgroundColor: "#76eee9", color: "#071523", borderColor: "#a6f6ef" }}
            >
              {isPlaying || promoPlaying ? (
                <span className="flex items-center justify-center gap-1">
                  <span aria-hidden="true" className="rounded-full" style={{ width: 3, height: 16, flex: "0 0 3px", backgroundColor: "#071523" }} />
                  <span aria-hidden="true" className="rounded-full" style={{ width: 3, height: 16, flex: "0 0 3px", backgroundColor: "#071523" }} />
                </span>
              ) : (
                <HugeiconsIcon icon={PlayIcon} size={18} fill="#071523" className="ml-0.5 text-[#071523]" style={{ color: "#071523", fill: "#071523" }} />
              )}
            </button>

            <button
              type="button"
              onClick={nextTrack}
              disabled={promoPlaying}
              className="flex h-8 w-8 items-center justify-center text-[#b2b2be] active:scale-90"
              aria-label="Titre suivant"
            >
              <HugeiconsIcon icon={NextIcon} size={18} strokeWidth={2} />
            </button>

            <button type="button" onClick={togglePlayerStyle} aria-pressed={playerStyle === "apple"} title={`Style ${playerStyle === "apple" ? "Apple" : "Audiva"} — cliquer pour changer`} className="audiva-player-style-button audiva-player-style-button--mobile">
              {playerStyle === "apple" ? "Apple" : "Audiva"}
            </button>

            <button
              type="button"
              onClick={() => setPlayerVisible(false)}
              aria-label="Fermer le lecteur"
              className="flex h-7 w-7 items-center justify-center rounded-full text-[#8c8d99] hover:text-rose-300"
            >
              <HugeiconsIcon icon={Cancel01Icon} size={15} strokeWidth={2.2} />
            </button>
          </div>
        </div>
      </div>
    </footer>
    )}</>}
    {pipWindow && createPortal(<MiniPlayerWindow key={track.id} pipWindow={pipWindow} track={track} cover={cover} audioRef={audioRef} promoPlaying={promoPlaying} play={play} pause={pause} previousTrack={previousTrack} nextTrack={nextTrack} />, pipWindow.document.getElementById("audiva-pip-root"))}
    <SpotifyDevicePicker open={spotifyDevicesOpen} anchor={spotifyDevicesAnchor} onClose={closeSpotifyDevices} onNotice={notifyQueue} onSelectDevice={selectSpotifyRemoteDevice} />
    </>;
}

function MiniPlayerWindow({ pipWindow, track, cover, audioRef, promoPlaying, play, pause, previousTrack, nextTrack }) {
  const currentTime = useLecteurStore(state => state.currentTime);
  const duration = useLecteurStore(state => state.duration);
  const isPlaying = useLecteurStore(state => state.isPlaying);
  const seek = useLecteurStore(state => state.seek);
  const upNextQueue = useLecteurStore(state => state.upNextQueue);
  const queue = useLecteurStore(state => state.queue);
  const currentIndex = useLecteurStore(state => state.currentIndex);
  const repeatMode = useLecteurStore(state => state.repeatMode);
  const cycleRepeatMode = useLecteurStore(state => state.cycleRepeatMode);
  const [selectedUpcoming, setSelectedUpcoming] = useState(0);
  const upcomingRailRef = useRef(null);
  const upcomingCardRefs = useRef([]);
  const upcoming = useMemo(() => {
    const seen = new Set([track?.id]);
    return [...(Array.isArray(upNextQueue) ? upNextQueue : []), ...(Array.isArray(queue) ? queue.slice(Math.max(0, Number(currentIndex) || 0) + 1) : [])]
      .filter(item => item?.id && !seen.has(item.id) && seen.add(item.id));
  }, [currentIndex, queue, track?.id, upNextQueue]);
  const selectedIndex = Math.min(selectedUpcoming, Math.max(0, upcoming.length - 1));
  const selectUpcoming = index => {
    const nextIndex = Math.max(0, Math.min(upcoming.length - 1, index));
    setSelectedUpcoming(nextIndex);
    upcomingCardRefs.current[nextIndex]?.scrollIntoView({ behavior: "smooth", block: "nearest", inline: "center" });
  };
  const format = value => `${Math.floor((value || 0) / 60)}:${String(Math.floor((value || 0) % 60)).padStart(2, "0")}`;
  const seekTo = value => {
    const position = Number(value);
    if (isLocalTrack(track) && audioRef.current && Number.isFinite(audioRef.current.duration)) audioRef.current.currentTime = position;
    seek(position);
  };
  return <div className="pip-card">
    <div className="pip-current">
      <PochetteImage unoptimized className="pip-cover" src={cover} alt={`Pochette de ${track.title}`} width={218} height={218} />
      <div className="pip-main">
        <div className="pip-brand">AUDIVA<span className="pip-brand-mark"> </span></div>
        <div className="pip-heading"><div className="pip-title">{promoPlaying ? "Audiva — votre univers musical" : track.title}</div></div>
        <div className="pip-artist">{promoPlaying ? "Message audio" : track.artist}</div>
        <input className="pip-progress" type="range" min="0" max={Math.max(1, duration)} step="0.1" value={Math.min(currentTime, duration || 0)} onChange={event => seekTo(event.target.value)} aria-label="Position de lecture" />
        <div className="pip-controls">
          <span className="pip-time">{format(currentTime)} / {format(duration)}</span>
          <button type="button" onClick={previousTrack} aria-label="Morceau précédent"><HugeiconsIcon icon={PreviousIcon} size={25}/></button>
          <button className="pip-play" type="button" onClick={promoPlaying ? undefined : isPlaying ? pause : play} disabled={promoPlaying} aria-label={isPlaying ? "Pause" : "Lecture"}><HugeiconsIcon icon={isPlaying ? PauseIcon : PlayIcon} size={28} fill="currentColor"/></button>
          <button type="button" onClick={nextTrack} aria-label="Morceau suivant"><HugeiconsIcon icon={NextIcon} size={25}/></button>
          <button type="button" aria-label={`Répétition : ${repeatMode}`} aria-pressed={repeatMode !== "off"} onClick={cycleRepeatMode}><HugeiconsIcon icon={RepeatIcon} size={23}/></button>
          <button className="pip-close" type="button" onClick={() => pipWindow.close()} aria-label="Fermer le mini-player"><HugeiconsIcon icon={Cancel01Icon} size={22}/></button>
        </div>
      </div>
    </div>
    <div className="pip-upnext">
      <div className="pip-upnext-head"><span className="pip-upnext-label">À suivre</span><span className="pip-queue-count">{upcoming.length} titre{upcoming.length !== 1 ? "s" : ""}</span><div className="pip-queue-nav"><button type="button" disabled={!upcoming.length || selectedIndex === 0} onClick={() => selectUpcoming(selectedIndex - 1)} aria-label="Voir les titres précédents"><HugeiconsIcon icon={ArrowLeft01Icon} size={22}/></button><button type="button" disabled={!upcoming.length || selectedIndex >= upcoming.length - 1} onClick={() => selectUpcoming(selectedIndex + 1)} aria-label="Voir les titres suivants"><HugeiconsIcon icon={ArrowRight01Icon} size={22}/></button></div></div>
      {upcoming.length ? <div className="pip-queue-stage"><button className="pip-rail-arrow" type="button" disabled={!upcoming.length || selectedIndex === 0} onClick={() => selectUpcoming(selectedIndex - 1)} aria-label="Titre précédent dans la file"><HugeiconsIcon icon={ArrowLeft01Icon} size={26}/></button><div className="pip-queue-rail" ref={upcomingRailRef}>{upcoming.map((item, index) => <button className="pip-next-card" data-selected={selectedIndex === index} ref={element => { upcomingCardRefs.current[index] = element; }} key={`${item.id}-${index}`} type="button" onClick={() => selectUpcoming(index)} title={`${item.title || "Titre inconnu"} — ${item.artist || "Artiste inconnu"}`}><span className="pip-next-art-frame"><PochetteImage unoptimized className="pip-next-cover" src={getTrackCover(item)} alt={`Pochette de ${item.title || "titre suivant"}`} width={112} height={112}/></span><span className="pip-next-number">{index + 1}</span><span className="pip-next-copy"><span className="pip-next-title">{item.title || "Titre inconnu"}</span><span className="pip-next-artist">{item.artist || "Artiste inconnu"}</span></span></button>)}</div><button className="pip-rail-arrow" type="button" disabled={!upcoming.length || selectedIndex >= upcoming.length - 1} onClick={() => selectUpcoming(selectedIndex + 1)} aria-label="Titre suivant dans la file"><HugeiconsIcon icon={ArrowRight01Icon} size={26}/></button></div> : <div className="pip-empty">Aucun morceau suivant dans la file</div>}
    </div>
  </div>;
}

function PlayerProgress({ audioRef, mobile = false, currentTimeOverride = null, durationOverride = null, disabled = false }) {
  const storedCurrentTime = useLecteurStore((state) => state.currentTime);
  const storedDuration = useLecteurStore((state) => state.duration);
  const currentTime = currentTimeOverride ?? storedCurrentTime;
  const duration = durationOverride ?? storedDuration;
  const seek = useLecteurStore((state) => state.seek);
  const formatTime = (value = 0) => `${Math.floor(value / 60)}:${String(Math.floor(value % 60)).padStart(2, "0")}`;
  const seekTo = (value) => {
    if (disabled) return;
    const track = useLecteurStore.getState().currentTrack;
    if (isLocalTrack(track) && audioRef.current && Number.isFinite(audioRef.current.duration)) audioRef.current.currentTime = value;
    seek(value);
  };
  return <div className={`flex w-full items-center ${mobile ? "gap-2.5" : "gap-3"}`}>
    <span className={`${mobile ? "text-[10px]" : "w-10 text-[11px] text-right"} font-semibold tabular-nums text-[#8c8d99] shrink-0`}>{formatTime(currentTime)}</span>
    <div className="flex-1 min-w-0"><ElasticSlider ariaLabel={disabled ? "Progression du message audio Audiva" : "Progression du morceau"} value={currentTime} startingValue={0} maxValue={duration || 100} stepSize={0.1} leftIcon={null} rightIcon={null} valuePosition="bubble" formatValue={formatTime} jumpToClick={!disabled} thumb thickness={mobile ? 4 : 5} activeThickness={mobile ? 7 : 9} rangeColor="#76eee9" trackColor="rgba(255, 255, 255, 0.14)" className="w-full" style={{ width: "100%", pointerEvents: disabled ? "none" : undefined, opacity: disabled ? 0.92 : 1 }} onChange={seekTo} onChangeEnd={seekTo} /></div>
    <span className={`${mobile ? "text-[10px]" : "w-10 text-[11px]"} text-left font-semibold tabular-nums text-[#8c8d99] shrink-0`}>{formatTime(duration)}</span>
  </div>;
}

function QueueList({ queue, currentIndex, currentTrack, upNextQueue, queueSourceName, onPlay, onRemove, onRemoveUpNext, onMove, onMoveUpNext, onPlayNext, onLike, onLyrics, onNavigate, onNotice }) {
  const [draggingItem, setDraggingItem] = useState(null);
  const upcoming = queue.map((item, index) => ({ item, index })).filter(({ index }) => index !== currentIndex);
  const moveTrack = (from, to) => {
    if (from === null || from === to) { setDraggingItem(null); return; }
    onMove(from, to);
    setDraggingItem(null);
  };
  const moveUpNextTrack = (from, to) => {
    if (from === null || from === to) { setDraggingItem(null); return; }
    onMoveUpNext(from, to);
    setDraggingItem(null);
  };

  return (
    <div className="min-h-0 flex-1 overflow-y-auto px-3 pb-5 pt-5">
      <p className="px-2 text-sm font-extrabold text-white">Titre en cours de lecture</p>
      <QueueItem item={currentTrack} queueIndex={currentIndex} isCurrent onPlay={() => onPlay(currentTrack)} onLike={onLike} onLyrics={onLyrics} onNavigate={onNavigate} onNotice={onNotice} onMoveUp={() => moveTrack(currentIndex, currentIndex - 1)} onMoveDown={() => moveTrack(currentIndex, currentIndex + 1)} canMoveUp={currentIndex > 0} canMoveDown={currentIndex < queue.length - 1} draggable onDragStart={() => setDraggingItem({ type: "queue", index: currentIndex })} onDragOver={(event) => event.preventDefault()} onDrop={() => draggingItem?.type === "queue" && moveTrack(draggingItem.index, currentIndex)} onDragEnd={() => setDraggingItem(null)} />
      {upNextQueue.length ? <>
        <div className="mt-6 flex items-center justify-between gap-2 px-2"><p className="text-sm font-extrabold text-white">Musique suivante</p><span className="text-right text-[10px] font-semibold text-[#a6f6ef]">Ajoutée manuellement · Glissez ou utilisez ↑ ↓</span></div>
        <div className="mt-2 space-y-0.5">
          {upNextQueue.map((item, index) => <QueueItem key={`${item.id}-next-${index}`} item={item} onPlay={() => onPlay(item)} onRemove={() => onRemoveUpNext(index)} onPlayNext={() => onPlayNext(item)} onLike={onLike} onLyrics={onLyrics} onNavigate={onNavigate} onNotice={onNotice} onMoveUp={() => onMoveUpNext(index, index - 1)} onMoveDown={() => onMoveUpNext(index, index + 1)} canMoveUp={index > 0} canMoveDown={index < upNextQueue.length - 1} draggable isDropTarget={draggingItem?.type === "up-next" && draggingItem.index !== index} onDragStart={() => setDraggingItem({ type: "up-next", index })} onDragOver={(event) => event.preventDefault()} onDrop={() => draggingItem?.type === "up-next" && moveUpNextTrack(draggingItem.index, index)} onDragEnd={() => setDraggingItem(null)} />)}
        </div>
      </> : null}
      <div className="mt-6 flex items-center justify-between gap-2 px-2"><p className="text-sm font-extrabold text-white">À suivre dans : {queueSourceName}</p><span className="text-right text-[10px] font-semibold text-[#8794ad]">Glissez ou utilisez ↑ ↓</span></div>
      {upcoming.length ? <div className="mt-2 space-y-0.5">{upcoming.map(({ item, index }) => <QueueItem key={`${item.id}-${index}`} item={item} queueIndex={index} onPlay={() => onPlay(item)} onRemove={() => onRemove(index)} onPlayNext={() => onPlayNext(item)} onLike={onLike} onLyrics={onLyrics} onNavigate={onNavigate} onNotice={onNotice} onMoveUp={() => moveTrack(index, index - 1)} onMoveDown={() => moveTrack(index, index + 1)} canMoveUp={index > 0} canMoveDown={index < queue.length - 1} draggable isDropTarget={draggingItem?.type === "queue" && draggingItem.index !== index} onDragStart={() => setDraggingItem({ type: "queue", index })} onDragOver={(event) => event.preventDefault()} onDrop={() => draggingItem?.type === "queue" && moveTrack(draggingItem.index, index)} onDragEnd={() => setDraggingItem(null)} />)}</div> : <p className="mx-2 mt-3 border border-white/8 bg-white/[.035] p-4 text-sm text-[#9ca7bd]">Aucun autre titre dans la file.</p>}
    </div>
  );
}

function RecentList({ tracks, onPlay }) {
  const listened = tracks;
  return (
    <div className="min-h-0 flex-1 overflow-y-auto px-3 pb-5 pt-5">
      {listened.length ? <div className="space-y-0.5">{listened.map((item, index) => <QueueItem key={`${item.id}-recent-${index}`} item={item} onPlay={() => onPlay(item)} compact />)}</div> : <div className="mx-2 mt-2 flex flex-col items-center border border-dashed border-white/12 bg-white/[.025] px-6 py-12 text-center"><HugeiconsIcon icon={Clock01Icon} size={26} className="text-[#a6f6ef]" /><p className="mt-3 text-sm font-bold">Votre historique est vide</p><p className="mt-1 text-xs leading-5 text-[#9ca7bd]">Les titres écoutés pendant cette session apparaîtront ici.</p></div>}
    </div>
  );
}

function QueueItem({ item, isCurrent = false, compact = false, onPlay, onRemove, onPlayNext, onLike, onLyrics, onNavigate, onNotice, onMoveUp, onMoveDown, canMoveUp, canMoveDown, draggable = false, isDropTarget = false, onDragStart, onDragOver, onDrop, onDragEnd }) {
  const [actionsOpen, setActionsOpen] = useState(false);
  if (!item) return null;
  const duration = typeof item.duration === "number" ? `${Math.floor(item.duration / 60)}:${String(Math.floor(item.duration % 60)).padStart(2, "0")}` : item.duration;
  const cover = item.cover || item.image || "/placeholders/audio-cover.svg";

  return (
    <article draggable={draggable} onDragStart={(event) => { event.dataTransfer.effectAllowed = "move"; event.dataTransfer.setData("text/plain", item.id); onDragStart?.(); }} onDragOver={onDragOver} onDrop={(event) => { event.preventDefault(); onDrop?.(); }} onDragEnd={onDragEnd} className={`group relative mt-2 flex items-center gap-3 px-2 py-2 transition ${isCurrent ? "bg-[#101b2d]" : "hover:bg-white/[.065]"} ${draggable ? "cursor-grab active:cursor-grabbing" : ""} ${isDropTarget ? "border-t-2 border-[#a6f6ef]" : ""}`}>
      <button type="button" onClick={onPlay} className="relative h-12 w-12 shrink-0 overflow-hidden text-left" aria-label={`Lire ${item.title}`}>
        <PochetteImage unoptimized src={cover} alt="" fill sizes="48px" className="object-cover" />
        <span className={`absolute inset-0 grid place-items-center bg-black/45 transition ${isCurrent ? "opacity-100" : "opacity-0 group-hover:opacity-100"}`}><HugeiconsIcon icon={PlayIcon} size={19} fill="currentColor" className="text-white" /></span>
      </button>
      <button type="button" onClick={onPlay} className="min-w-0 flex-1 text-left">
        <p className={`truncate text-sm font-bold ${isCurrent ? "text-[#a6f6ef]" : "text-white"}`}>{item.title}</p>
        <p className="mt-0.5 truncate text-xs font-medium text-[#aeb7c9]">{item.artist}</p>
        {!compact && duration ? <p className="mt-1 text-[10px] font-semibold text-[#6f7c95]">{duration}</p> : null}
      </button>
      {isCurrent ? <span className="flex h-5 items-end gap-[2px] px-1" aria-label="En lecture"><i className="h-2 w-[2px] animate-pulse bg-[#a6f6ef]" /><i className="h-4 w-[2px] animate-pulse bg-[#a6f6ef] [animation-delay:120ms]" /><i className="h-3 w-[2px] animate-pulse bg-[#a6f6ef] [animation-delay:240ms]" /></span> : null}
      {!compact ? <div className="relative flex items-center gap-0.5"><button type="button" disabled={!canMoveUp} onClick={() => onMoveUp?.()} className="grid h-7 w-6 place-items-center text-white/45 opacity-0 transition hover:bg-white/10 hover:text-[#a6f6ef] group-hover:opacity-100 disabled:pointer-events-none disabled:opacity-0" aria-label={`Monter ${item.title}`}><HugeiconsIcon icon={ArrowUp01Icon} size={16} strokeWidth={2.4} /></button><button type="button" disabled={!canMoveDown} onClick={() => onMoveDown?.()} className="grid h-7 w-6 place-items-center text-white/45 opacity-0 transition hover:bg-white/10 hover:text-[#a6f6ef] group-hover:opacity-100 disabled:pointer-events-none disabled:opacity-0" aria-label={`Descendre ${item.title}`}><HugeiconsIcon icon={ArrowDown01Icon} size={16} strokeWidth={2.4} /></button><button type="button" onClick={() => setActionsOpen((open) => !open)} className="grid h-8 w-8 place-items-center text-white/55 opacity-0 transition hover:bg-white/10 hover:text-white group-hover:opacity-100 focus:opacity-100" aria-label={`Options pour ${item.title}`}><HugeiconsIcon icon={MoreHorizontalIcon} size={20} strokeWidth={2.4} /></button>{actionsOpen ? <TrackContextMenu item={item} onClose={() => setActionsOpen(false)} onRemove={onRemove} onPlayNext={onPlayNext} onLike={onLike} onLyrics={onLyrics} onNavigate={onNavigate} onNotice={onNotice} /> : null}</div> : null}
    </article>
  );
}

function TrackContextMenu({ item, onClose, onRemove, onPlayNext, onLike, onLyrics, onNavigate, onNotice }) {
  const saveToPlaylist = (playlist) => {
    const key = "audiva-playlist-tracks";
    const saved = JSON.parse(window.localStorage.getItem(key) || "{}");
    const ids = new Set(saved[playlist] || []);
    ids.add(item.id);
    window.localStorage.setItem(key, JSON.stringify({ ...saved, [playlist]: [...ids] }));
    onNotice(`${item.title} a été ajouté à « ${playlist} »`);
    onClose();
  };

  const shareTrack = async () => {
    const shareData = { title: item.title, text: `${item.title} — ${item.artist}`, url: window.location.href };
    if (navigator.share) await navigator.share(shareData);
    else await navigator.clipboard?.writeText(`${shareData.text} — ${shareData.url}`);
    onNotice("Lien du titre copié");
    onClose();
  };

  const action = (label, icon, callback, danger = false) => <button type="button" key={label} onClick={() => { callback(); onClose(); }} className={`flex w-full items-center gap-3 px-3 py-2.5 text-left text-sm font-medium transition hover:bg-white/[.07] ${danger ? "text-rose-200" : "text-[#e5e9f4]"}`}><HugeiconsIcon icon={icon} size={18} strokeWidth={2} className="shrink-0 text-[#aeb8cb]" />{label}</button>;
  return <div role="menu" className="absolute right-0 top-9 z-30 w-64 border border-white/12 bg-[#202124] py-1.5 shadow-2xl">
    <p className="px-3 pb-1 pt-1 text-[10px] font-bold uppercase tracking-[.15em] text-[#a6f6ef]">Actions Audiva</p>
    {action("Ajouter à Chill & Relax", Add01Icon, () => saveToPlaylist("Chill & Relax"))}
    {action("Ajouter à Focus & Study", Add01Icon, () => saveToPlaylist("Focus & Study"))}
    <div className="my-1 border-t border-white/10" />
    {action("Ajouter aux favoris", FavouriteIcon, () => { onLike(item); onNotice("Ajouté à vos favoris"); })}
    {onPlayNext ? action("Lire juste après", NextIcon, () => { onPlayNext(); onNotice("Le titre sera lu juste après"); }) : null}
    {onRemove ? action("Retirer de la file d’attente", Cancel01Icon, () => { onRemove(); onNotice("Titre retiré de la file"); }, true) : null}
    <div className="my-1 border-t border-white/10" />
    {action("Afficher les paroles", Mic01Icon, () => onLyrics(item))}
    {action("Voir l’artiste", UserIcon, () => onNavigate(item.artist))}
    {action("Voir l’album", Album01Icon, () => onNavigate(item.album || item.title))}
    {action("Partager", Share01Icon, shareTrack)}
  </div>;
}
