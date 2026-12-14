"use client";

import { PochetteImage } from "@/composants/ui/PochetteImage";

import { authorizeSpotify, connectSpotify, saveSpotifyPlaylistToLibrary, spotifyItem, spotifyRequestAll } from "@/domaines/statistiques/services/spotify";
import { startTrackDrag } from "@/utilitaires/trackDrag";
import Image from "next/image";
import Link from "next/link";
import { Suspense, useEffect, useState } from "react";
import { useRouter, useSearchParams } from "next/navigation";
import { HugeiconsIcon } from "@hugeicons/react";
import { Album01Icon, ArrowRight01Icon, Cancel01Icon, CheckmarkCircle02Icon, CompassIcon, FavouriteIcon, LibraryIcon, MusicNote01Icon, PlayIcon, Queue01Icon, Search01Icon, UserIcon } from "@hugeicons/core-free-icons";
import { useLecteurControlsStore } from "@/domaines/lecteur/stores/lecteurStore";
import { useBibliothequeStore } from "@/domaines/bibliotheque/stores/bibliothequeStore";
import { searchContent } from "@/domaines/recherche/services/rechercheService";
import { useDebounce } from "@/hooks/useDebounce";
import { cacheFollowedSpotifyPlaylistSnapshot, readFollowedSpotifyPlaylists, rememberFollowedSpotifyPlaylist } from "@/domaines/statistiques/services/spotifyLibraryCache";

const categories = [
  { name: "Afro fusion", query: "Afro fusion", genre: "afrobeat", image: "/hero-tendances.jpg", color: "from-[#d86a38]/80 to-[#17213e]" },
  { name: "Indie nocturne", query: "Indie nocturne", genre: "indie", image: "/hero-recommandation.jpg", color: "from-[#4f3ac8]/75 to-[#071427]" },
  { name: "Électronique", query: "Électronique", genre: "electronic", image: "/hero-playlist.jpg", color: "from-[#15789b]/70 to-[#061a2b]" },
  { name: "Soul & Jazz", query: "Soul & Jazz", genre: "soul", image: "/hero-decouverte.jpg", color: "from-[#0f8c78]/70 to-[#061827]" },
];
const filters = ["Tout", "Titres", "Artistes", "Albums", "Playlists"];
const RECENT_SEARCHES_KEY = "audiva-recent-searches";

export default function RecherchePage() {
  return <Suspense fallback={<SearchFallback />}><RechercheRoute /></Suspense>;
}

function RechercheRoute() {
  const searchParams = useSearchParams();
  const initialQuery = searchParams.get("q") || "";
  const initialGenre = searchParams.get("genre") || "";
  return <RechercheContent key={`${initialQuery}:${initialGenre}`} initialQuery={initialQuery} initialGenre={initialGenre} />;
}

function RechercheContent({ initialQuery, initialGenre }) {
  const router = useRouter();
  const [query, setQuery] = useState(initialQuery);
  const [genre, setGenre] = useState(initialGenre);
  const [filter, setFilter] = useState(initialGenre ? "Titres" : "Tout");
  const [recent, setRecent] = useState([]);
  const [notice, setNotice] = useState("");
  const [followedPlaylistIds, setFollowedPlaylistIds] = useState(() => new Set());
  const [followedPlaylists, setFollowedPlaylists] = useState([]);
  const [followingPlaylistId, setFollowingPlaylistId] = useState("");
  const [needsSpotifyPermission, setNeedsSpotifyPermission] = useState(false);
  const { currentTrack, isPlaying, setCurrentTrack, play, pause, toggleLike, likedTrackIds, addToQueue } = useLecteurControlsStore();
  const localTracks = useBibliothequeStore((state) => state.tracks);
  const debouncedQuery = useDebounce(query.trim(), 400);
  const [searchState, setSearchState] = useState({ results: [], loading: false, unavailable: false, message: "" });
  useEffect(() => {
    const timer = window.setTimeout(() => {
      const saved = readFollowedSpotifyPlaylists();
      setFollowedPlaylists(saved);
      setFollowedPlaylistIds(new Set(saved.map(item => item.providerId)));
    }, 0);
    return () => window.clearTimeout(timer);
  }, []);
  const providerFilter = genre ? "tracks" : { Tout: "all", Titres: "tracks", Artistes: "artists", Albums: "albums", Playlists: "playlists" }[filter];
  useEffect(() => {
    const timer = window.setTimeout(() => {
      let stored = [];
      try {
        const saved = JSON.parse(window.localStorage.getItem(RECENT_SEARCHES_KEY) || "[]");
        if (Array.isArray(saved) && saved.length) stored = saved.filter((item) => typeof item === "string").slice(0, 8);
      } catch { /* La liste par défaut reste disponible. */ }
      const initial = initialQuery.trim();
      const next = initial ? [initial, ...stored.filter((item) => item.toLocaleLowerCase() !== initial.toLocaleLowerCase())].slice(0, 8) : stored;
      setRecent(next);
      if (initial) { try { window.localStorage.setItem(RECENT_SEARCHES_KEY, JSON.stringify(next)); } catch { /* stockage indisponible */ } }
    }, 0);
    return () => window.clearTimeout(timer);
  }, [initialQuery]);
  const saveRecent = (items) => {
    const next = items.slice(0, 8);
    setRecent(next);
    try { window.localStorage.setItem(RECENT_SEARCHES_KEY, JSON.stringify(next)); } catch { /* stockage indisponible */ }
  };
  const addRecentSearch = (value) => {
    const cleanValue = value.trim();
    if (!cleanValue) return;
    saveRecent([cleanValue, ...recent.filter((item) => item.toLocaleLowerCase() !== cleanValue.toLocaleLowerCase())]);
  };
  useEffect(() => {
    const controller = new AbortController();
    const task = window.setTimeout(() => {
      if (!debouncedQuery) { setSearchState({ results: [], loading: false, unavailable: false, message: "" }); return; }
      setSearchState((state) => ({ ...state, loading: true }));
      searchContent(genre ? `genre:${genre}` : debouncedQuery, { type: providerFilter, localTracks, signal: controller.signal })
        .then(({ results, unavailable, message }) => { if (!controller.signal.aborted) setSearchState({ results, unavailable, message, loading: false }); })
        .catch(() => { if (!controller.signal.aborted) setSearchState({ results: [], unavailable: true, loading: false }); });
    }, 0);
    return () => { window.clearTimeout(task); controller.abort(); };
  }, [debouncedQuery, providerFilter, localTracks, genre]);
  const searching = query.trim().length > 0;
  const notify = (message) => { setNotice(message); window.setTimeout(() => setNotice(""), 2200); };
  const followPlaylist = async (playlist) => {
    if (!playlist?.providerId || followingPlaylistId) return;
    setFollowingPlaylistId(playlist.providerId);
    try {
      await saveSpotifyPlaylistToLibrary(playlist.providerId);
      setFollowedPlaylistIds(current => new Set(current).add(playlist.providerId));
      const saved = rememberFollowedSpotifyPlaylist(playlist);
      try {
        const page = await spotifyRequestAll(`playlists/${encodeURIComponent(playlist.providerId)}/items?limit=50&market=from_token`, { maxPages: 10 });
        const tracks = (page.items || []).map(row => row.item || row.track || row).filter(item => item?.type === "track" && item.id).map(item => spotifyItem(item, "tracks"));
        cacheFollowedSpotifyPlaylistSnapshot(playlist.providerId, null, tracks);
      } catch { /* Spotify peut autoriser le suivi tout en limitant l’accès à la liste des titres. */ }
      setFollowedPlaylists(readFollowedSpotifyPlaylists());
      setNeedsSpotifyPermission(false);
      notify(saved ? `« ${playlist.title} » est suivie et mémorisée sur cet appareil.` : `« ${playlist.title} » est suivie dans Spotify.`);
    } catch (error) {
      const permissionMissing = /403|autorisation|scope/i.test(error?.message || "");
      setNeedsSpotifyPermission(permissionMissing);
      setNotice(permissionMissing ? "Spotify doit autoriser Audiva à ajouter des playlists à votre bibliothèque." : error?.message || "Impossible de suivre cette playlist pour le moment.");
    } finally {
      setFollowingPlaylistId("");
    }
  };
  const submit = (event) => { event.preventDefault(); if (!query.trim()) return; addRecentSearch(query); router.replace(`/recherche?q=${encodeURIComponent(query.trim())}${genre ? `&genre=${encodeURIComponent(genre)}` : ""}`); };
  const playTrack = (track) => { if (currentTrack?.id === track.id && isPlaying) pause(); else { setCurrentTrack(track); play(); } };
  const openResult = (item) => {
    addRecentSearch(item.title);
    if (item.provider === "spotify" && item.type === "tracks") { playTrack(item); return; }
    const resourceId = encodeURIComponent(item.provider && item.providerId ? `${item.provider}:${item.providerId}` : item.id);
    const routesByType = { artists: `/artistes/${resourceId}`, albums: `/albums/${resourceId}`, playlists: `/playlists/${resourceId}` };
    router.push(routesByType[item.type] || `/recherche?q=${encodeURIComponent(item.title)}`);
  };

  return <main className="min-h-screen bg-[#060b18] pb-32 text-[#eff4ff] lg:flex">
    <div className="min-w-0 flex-1">
      <section className="audiva-theme-banner audiva-search-banner relative isolate overflow-hidden rounded-[28px] border border-white/[.07] bg-[#080f20] px-5 pb-11 pt-10 sm:px-10 lg:px-14">
        <Image src="/recherche2.jpg" alt="" fill priority className="-z-20 object-cover object-[65%_44%] opacity-30" />
        <div className="audiva-search-banner-shade absolute inset-0 -z-10 bg-[linear-gradient(90deg,#060b18_4%,rgba(6,11,24,.88)_42%,rgba(6,11,24,.32)),linear-gradient(180deg,transparent_45%,#060b18_100%)]" />
        <div className="mx-auto max-w-[1500px]"><span className="audiva-search-explorer-label inline-flex items-center gap-2 border border-[#72eee7]/35 bg-[#06192c]/65 px-3 py-1.5 text-[11px] font-bold uppercase tracking-[.14em] text-[#86f0ff] backdrop-blur"><HugeiconsIcon icon={CompassIcon} size={15} strokeWidth={2.3} />Explorer Audiva</span><h1 className="audiva-search-title mt-5 text-4xl font-black tracking-[-.055em] text-white sm:text-6xl">Trouve le son<br />qui te ressemble.</h1><p className="audiva-search-description mt-4 max-w-xl text-sm leading-6 text-[#c1cce3] sm:text-base">Explore le catalogue Spotify, tes artistes et tes playlists. Tes fichiers locaux restent accessibles dans Audiva.</p><p className="mt-6 hidden items-center gap-2 text-sm font-semibold text-[#b9c7e2] md:flex"><HugeiconsIcon icon={Search01Icon} size={18} className="text-[#72eee7]" />Utilisez la recherche dans la barre de navigation pour explorer Audiva.</p><form onSubmit={submit} className="rounded-full mt-7 flex max-w-2xl items-center border border-white/14 bg-[#07111f]/80 p-1.5 shadow-2xl backdrop-blur-xl transition focus-within:border-[#72eee7]/55 md:hidden"><HugeiconsIcon icon={Search01Icon} size={22} strokeWidth={2.25} className="ml-3 text-[#91a2c2]" /><input value={query} onChange={(event) => { setGenre(""); setFilter("Tout"); setQuery(event.target.value); }} placeholder="Titre, artiste, album, playlist…" className="h-11 min-w-0 flex-1 bg-transparent px-3 text-sm font-medium text-white outline-none placeholder:text-[#8694af]" />{query ? <button type="button" onClick={() => { setGenre(""); setFilter("Tout"); setQuery(""); }} aria-label="Effacer la recherche" className="grid h-9 w-9 place-items-center text-[#95a2bb] transition hover:bg-white/10 hover:text-white"><HugeiconsIcon icon={Cancel01Icon} size={19} strokeWidth={2.3} /></button> : null}<button type="submit" className="bg-[#72eee7] px-4 py-3 text-sm font-extrabold text-[#061426] transition hover:bg-white">OK</button></form></div>
      </section>

      <section className="mx-auto w-full max-w-[1500px] px-4 py-8 sm:px-7 xl:px-9">
        {searchState.unavailable && <div role="status" className="mb-6 flex flex-wrap items-center gap-4 rounded-2xl border border-[#76eee9]/20 bg-[#76eee9]/5 p-4"><p className="text-sm text-[#c1d5d5]">{searchState.message || "La recherche en ligne est momentanément indisponible."} Vos fichiers locaux restent accessibles.</p><button type="button" className="rounded-full bg-[#76eee9] px-4 py-2 text-xs font-semibold text-[#08231f]" onClick={()=>connectSpotify().catch(e=>notify(e.message))}>Associer mon compte</button></div>}{searching ? <SearchResults results={searchState.results} loading={searchState.loading} unavailable={searchState.unavailable} genre={genre} genreLabel={query} filter={filter} setFilter={setFilter} onPlay={playTrack} onLike={(track) => { toggleLike(track); notify(likedTrackIds.includes(track.id) ? "Retiré des favoris" : "Ajouté aux favoris"); }} onQueue={(track) => { addToQueue(track); notify(`${track.title} ajouté à la file d’attente`); }} onFollowPlaylist={followPlaylist} followedPlaylistIds={followedPlaylistIds} followingPlaylistId={followingPlaylistId} onNavigate={openResult} currentTrack={currentTrack} isPlaying={isPlaying} /> : <><BrowseView recent={recent} setQuery={(value) => { setGenre(""); setFilter("Tout"); setQuery(value); }} setRecent={saveRecent} onExplore={(category) => { addRecentSearch(category.query); setQuery(category.query); setGenre(category.genre || ""); setFilter(category.genre ? "Titres" : "Tout"); }} />{followedPlaylists.length > 0 && <FollowedSpotifyPlaylists items={followedPlaylists} onOpen={playlist => router.push(`/playlists/${encodeURIComponent(`spotify:${playlist.providerId}`)}`)} />}</>}
      </section>
    </div>
    {notice ? <div role="status" className="fixed bottom-24 right-5 z-[70] flex max-w-[calc(100vw-24px)] items-center gap-3 border border-[#72eee7]/30 bg-[#112139] px-4 py-3 pr-2 text-sm font-bold text-[#c8fffb] shadow-2xl"><span>{notice}{needsSpotifyPermission && <button type="button" className="ml-3 whitespace-nowrap underline underline-offset-2" onClick={() => authorizeSpotify({ returnTo: `${window.location.pathname}${window.location.search}` }).catch(error => setNotice(error.message))}>Autoriser Spotify</button>}</span><button type="button" onClick={() => { setNotice(""); setNeedsSpotifyPermission(false); }} aria-label="Fermer le message" className="grid h-7 w-7 shrink-0 place-items-center rounded-full hover:bg-white/10"><HugeiconsIcon icon={Cancel01Icon} size={16}/></button></div> : null}
  </main>;
}

function SearchFallback() {
  return <main className="min-h-screen bg-[#060b18] pb-32 text-[#eff4ff] lg:flex"><div className="min-w-0 flex-1 px-5 pt-10 sm:px-10 lg:px-14"><div className="h-72 animate-pulse bg-[#0b1426]" /></div></main>;
}

function SearchResults({ results, loading, unavailable, genre, genreLabel, filter, setFilter, onPlay, onLike, onQueue, onFollowPlaylist, followedPlaylistIds, followingPlaylistId, onNavigate, currentTrack, isPlaying }) {
  return <><div className="flex flex-wrap items-end justify-between gap-5"><div><p className="text-xs font-bold uppercase tracking-[.14em] text-[#72eee7]">{genre ? `TITRES · ${genreLabel}` : "Résultats Audiva"}</p><h2 className="mt-2 text-2xl font-extrabold text-white">{loading ? "Recherche…" : `${results.length} résultat${results.length !== 1 ? "s" : ""}`}</h2></div>{genre ? <span className="rounded-full border border-[#72eee7]/30 bg-[#72eee7]/10 px-4 py-2 text-xs font-bold text-[#a6f6ef]">Genre : {genreLabel}</span> : <div className="flex flex-wrap gap-2">{filters.map((name) => <button type="button" key={name} onClick={() => setFilter(name)} className={`rounded-full px-4 py-2 text-xs font-bold transition ${filter === name ? "bg-[#72eee7] text-[#061426]" : "border border-white/10 bg-white/[.035] text-[#aebad0] hover:border-[#72eee7]/40 hover:text-white"}`}>{name}</button>)}</div>}</div>{unavailable ? <p className="mt-4 text-xs text-[#aebad0]">Certains résultats peuvent être temporairement indisponibles.</p> : null}{results.length ? <div className="mt-6 grid gap-2">{results.map((item) => <SearchResult key={item.id} item={item} onPlay={onPlay} onLike={onLike} onQueue={onQueue} onFollowPlaylist={onFollowPlaylist} followed={followedPlaylistIds.has(item.providerId)} following={followingPlaylistId === item.providerId} onNavigate={onNavigate} active={currentTrack?.id === item.id && isPlaying} />)}</div> : !loading && <div className="mt-7 border border-dashed border-white/15 bg-[#0a1221] px-6 py-16 text-center"><HugeiconsIcon icon={Search01Icon} size={31} className="mx-auto text-[#72eee7]" /><h3 className="mt-4 text-lg font-extrabold text-white">Aucun résultat trouvé</h3><p className="mt-2 text-sm text-[#91a0bd]">Essaie avec un autre mot-clé, un artiste ou un genre.</p></div>}</>;
}

function SearchResult({ item, onPlay, onLike, onQueue, onFollowPlaylist, followed, following, onNavigate, active }) {
  const isTrack = item.type === "tracks";
  const typeIcon = item.type === "artists" ? UserIcon : item.type === "albums" ? Album01Icon : item.type === "playlists" ? LibraryIcon : MusicNote01Icon;
  const label = { tracks: "Titres", artists: "Artistes", albums: "Albums", playlists: "Playlists" }[item.type] || item.type;
  return <article draggable={isTrack} onDragStart={event => { if (isTrack) startTrackDrag(event, item); }} className={`group flex items-center gap-3 border border-transparent px-3 py-2.5 transition hover:border-white/[.08] hover:bg-white/[.045] ${active ? "bg-[#11284a]/65" : ""}`}><button type="button" onClick={() => isTrack ? onPlay(item) : onNavigate(item)} className="relative h-14 w-14 shrink-0 overflow-hidden bg-[#11213b]"><PochetteImage unoptimized src={item.image || "/placeholders/audio-cover.svg"} alt="" fill sizes="56px" className={`object-cover ${item.type === "artists" ? "rounded-full" : ""}`} /><span className="absolute inset-0 grid place-items-center bg-black/45 opacity-0 transition group-hover:opacity-100"><HugeiconsIcon icon={isTrack ? PlayIcon : ArrowRight01Icon} size={20} fill={isTrack ? "currentColor" : "none"} /></span></button><button type="button" onClick={() => isTrack ? onPlay(item) : onNavigate(item)} className="min-w-0 flex-1 text-left"><p className={`truncate text-sm font-extrabold ${active ? "text-[#72eee7]" : "text-white"}`}>{item.title}</p><p className="mt-1 truncate text-xs text-[#96a5c0]">{item.artist}</p></button><span className="hidden items-center gap-1.5 text-[10px] font-bold uppercase tracking-[.12em] text-[#7f8da8] sm:flex"><HugeiconsIcon icon={typeIcon} size={14} />{label}</span>{isTrack ? <div className="flex items-center gap-1"><button type="button" onClick={() => onLike(item)} aria-label="Favori" className="grid h-9 w-9 place-items-center text-[#9eabc3] transition hover:bg-white/10 hover:text-[#72eee7]"><HugeiconsIcon icon={FavouriteIcon} size={19} strokeWidth={2.1} /></button><button type="button" onClick={() => onQueue(item)} aria-label="Ajouter à la file" className="grid h-9 w-9 place-items-center text-[#9eabc3] transition hover:bg-white/10 hover:text-[#72eee7]"><HugeiconsIcon icon={Queue01Icon} size={19} strokeWidth={2.1} /></button></div> : item.type === "playlists" && item.provider === "spotify" ? <div className="flex shrink-0 items-center gap-1"><button type="button" disabled={following || followed} onClick={() => onFollowPlaylist(item)} aria-label={followed ? `Playlist ${item.title} suivie` : `Suivre ${item.title} sur Spotify`} title={followed ? "Ajoutée à votre bibliothèque Spotify" : "Suivre sur Spotify"} className="inline-flex h-9 items-center justify-center gap-1.5 rounded-full border border-white/10 px-2.5 text-xs font-bold text-[#a6f6ef] transition hover:border-[#72eee7]/40 hover:bg-[#72eee7]/10 disabled:opacity-70 sm:px-3">{followed ? <HugeiconsIcon icon={CheckmarkCircle02Icon} size={16}/> : <HugeiconsIcon icon={following ? Search01Icon : LibraryIcon} size={16}/>}<span className="hidden sm:inline">{followed ? "Suivie" : following ? "Ajout…" : "Suivre"}</span></button><button type="button" onClick={() => onNavigate(item)} aria-label={`Ouvrir ${item.title}`} className="grid h-9 w-9 place-items-center text-[#9eabc3] transition hover:bg-white/10 hover:text-[#72eee7]"><HugeiconsIcon icon={ArrowRight01Icon} size={19} strokeWidth={2.3} /></button></div> : <button type="button" onClick={() => onNavigate(item)} className="grid h-9 w-9 place-items-center text-[#9eabc3] transition hover:bg-white/10 hover:text-[#72eee7]"><HugeiconsIcon icon={ArrowRight01Icon} size={19} strokeWidth={2.3} /></button>}</article>;
}

function FollowedSpotifyPlaylists({ items, onOpen }) {
  return <section className="mt-12" aria-labelledby="audiva-followed-spotify-title"><header className="flex flex-wrap items-end justify-between gap-3"><div><p className="text-xs font-bold uppercase tracking-[.14em] text-[#72eee7]">Sur cet appareil</p><h2 id="audiva-followed-spotify-title" className="mt-2 text-2xl font-extrabold text-white">Playlists Spotify suivies</h2><p className="mt-1 text-sm text-[#91a0bd]">Leurs informations restent accessibles hors ligne.</p></div><span className="text-xs font-semibold text-[#91a0bd]">{items.length} playlist{items.length !== 1 ? "s" : ""}</span></header><div className="mt-5 grid gap-3 sm:grid-cols-2 xl:grid-cols-3">{items.map(playlist => <button key={playlist.providerId} type="button" onClick={() => onOpen(playlist)} className="group flex min-w-0 items-center gap-3 border border-white/10 bg-white/[.035] p-3 text-left transition hover:border-[#72eee7]/35 hover:bg-white/[.07]"><span className="relative h-14 w-14 shrink-0 overflow-hidden bg-white/10">{playlist.cover ? <PochetteImage unoptimized src={playlist.cover} alt="" fill sizes="56px" className="object-cover" /> : <HugeiconsIcon icon={LibraryIcon} size={20} className="absolute inset-0 m-auto text-[#72eee7]" />}</span><span className="min-w-0 flex-1"><strong className="block truncate text-sm text-white">{playlist.title}</strong><span className="mt-1 block truncate text-xs text-[#aab6ca]">{playlist.owner || playlist.artist || "Spotify"}</span><span className="mt-1 block text-[11px] text-[#72eee7]">{playlist.tracks?.length ? `${playlist.tracks.length} titres mémorisés` : "Infos mémorisées · audio Spotify en ligne"}</span></span><HugeiconsIcon icon={ArrowRight01Icon} size={18} className="shrink-0 text-[#91a0bd] transition group-hover:translate-x-0.5 group-hover:text-[#72eee7]" /></button>)}</div></section>;
}

function BrowseView({ recent, setQuery, setRecent, onExplore }) {
  return <div className="space-y-12"><section><div className="flex items-center justify-between"><div><p className="text-xs font-bold uppercase tracking-[.14em] text-[#72eee7]">Continue l&apos;exploration</p><h2 className="mt-2 text-2xl font-extrabold text-white">Recherches récentes</h2></div><button type="button" onClick={() => setRecent([])} className="text-xs font-bold text-[#91a0bd] transition hover:text-[#72eee7]">Effacer</button></div>{recent.length ? <div className="mt-5 flex gap-3 overflow-x-auto pb-1 audiva-carousel">{recent.map((item, index) => <button type="button" key={item} onClick={() => setQuery(item)} className="audiva-search-recent-card rounded-2xl group relative h-32 w-40 shrink-0 overflow-hidden border border-white/[.08] bg-[#0b1426] p-4 text-left transition hover:-translate-y-1 hover:border-[#72eee7]/45"><Image src={["/hero-recommandation.jpg", "/hero-tendances.jpg", "/hero-decouverte.jpg", "/hero-playlist.jpg"][index % 4]} alt="" fill className="object-cover opacity-40 transition group-hover:scale-105 group-hover:opacity-60" /><span className="audiva-search-recent-shade absolute inset-0" /><span className="relative z-[1]"><HugeiconsIcon icon={Search01Icon} size={18} className="text-[#72eee7]" /><span className="audiva-search-recent-title mt-7 block truncate text-sm font-extrabold">{item}</span><span className="audiva-search-recent-subtitle mt-1 block text-xs">Recherche récente</span></span></button>)}</div> : <p className="mt-5 text-sm text-[#91a0bd]">Vos prochaines recherches apparaîtront ici.</p>}</section><section><div className="flex items-end justify-between"><div><p className="text-xs font-bold uppercase tracking-[.14em] text-[#72eee7]">Pour vous</p><h2 className="mt-2 text-2xl font-extrabold text-white">Explorez par ambiance</h2></div><Link href="/decouverte" className="inline-flex items-center gap-1 text-xs font-bold text-[#91a0bd] hover:text-[#72eee7]">Voir tout <HugeiconsIcon icon={ArrowRight01Icon} size={15} /></Link></div><div className="mt-5 grid gap-3 sm:grid-cols-2 xl:grid-cols-4">{categories.map((category) => <button type="button" key={category.name} onClick={() => onExplore(category)} className={`audiva-search-category-card group relative rounded-3xl min-h-[170px] overflow-hidden bg-gradient-to-br ${category.color} p-5 text-left transition hover:-translate-y-1`}><Image src={category.image} alt="" fill className="object-cover opacity-35 transition duration-500 group-hover:scale-110 group-hover:opacity-55" /><div className="audiva-search-category-shade absolute inset-0" /><span className="relative z-[1] flex h-full flex-col justify-end"><HugeiconsIcon icon={CompassIcon} size={20} className="audiva-search-category-icon mb-auto" /><span className="audiva-search-category-title text-xl font-extrabold">{category.name}</span><span className="audiva-search-category-subtitle mt-1 text-xs font-medium">Lancer l&apos;exploration</span></span></button>)}</div></section></div>;
}
