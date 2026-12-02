"use client";

import { PochetteImage } from "@/composants/ui/PochetteImage";
import { PlayingIndicator } from "@/composants/ui/PlayingIndicator";
import { NowPlayingStatus } from "@/composants/ui/NowPlayingStatus";
import { isSameTrack } from "@/utilitaires/isSameTrack";
import { getTrackCover } from "@/utilitaires/getTrackCover";
import { formatTrackDuration } from "@/utilitaires/musicDisplay";

import { startTrackDrag } from "@/utilitaires/trackDrag";
import Image from "next/image";
import Link from "next/link";
import { useMemo, useState, useSyncExternalStore } from "react";
import { useRouter } from "next/navigation";
import { HugeiconsIcon } from "@hugeicons/react";
import { Add01Icon, Cancel01Icon, FavouriteIcon, MoreHorizontalIcon, PlayIcon, Queue01Icon, Search01Icon, Share01Icon } from "@hugeicons/core-free-icons";
import CreatePlaylistButton from "@/domaines/playlists/composants/CreatePlaylistButton";
import { useLecteurControlsStore } from "@/domaines/lecteur/stores/lecteurStore";
import { useBibliothequeStore } from "@/domaines/bibliotheque/stores/bibliothequeStore";
import { usePlaylistsStore } from "@/domaines/playlists/stores/playlistsStore";

const sortOptions = {
  recent: "Ajoutés récemment",
  title: "Titre : A à Z",
  artist: "Artiste : A à Z",
};

export default function FavorisPage() {
  const router = useRouter();
  const mounted = useSyncExternalStore(() => () => {}, () => true, () => false);
  const [query, setQuery] = useState("");
  const [sort, setSort] = useState("recent");
  const [menuId, setMenuId] = useState(null);
  const [notice, setNotice] = useState("");
  const { likedTrackIds, likedTracks, currentTrack, isPlaying, setCurrentTrack, setQueue, play, pause, toggleLike, addToQueue } = useLecteurControlsStore(); const { tracks: localTracks } = useBibliothequeStore();
  const favoritePlaylists = usePlaylistsStore((state) => state.favoritePlaylists);
  const playlists = usePlaylistsStore((state) => state.playlists);
  const togglePlaylistFavorite = usePlaylistsStore((state) => state.togglePlaylistFavorite);
  const visibleFavoritePlaylists = [...favoritePlaylists.filter((playlist) => playlist.id !== "audiva-liked-tracks"), ...playlists.filter((playlist) => playlist.id === "audiva-liked-tracks")];

  const favorites = useMemo(() => {
    const collection = [...new Map([...localTracks, ...likedTracks].map((track) => [track.id, track])).values()].filter((track) => likedTrackIds.includes(track.id));
    const normalizedQuery = query.trim().toLowerCase();
    const filtered = normalizedQuery ? collection.filter((track) => `${track.title} ${track.artist} ${track.album}`.toLowerCase().includes(normalizedQuery)) : collection;
    return [...filtered].sort((a, b) => sort === "title" ? a.title.localeCompare(b.title) : sort === "artist" ? a.artist.localeCompare(b.artist) : 0);
  }, [likedTrackIds, likedTracks, localTracks, query, sort]);
  const displayFavorites = mounted ? favorites : [];
  const totalDuration = displayFavorites.reduce((total, track) => total + (track.duration || 0), 0);
  const formatTime = (seconds) => `${Math.floor(seconds / 60)} min`;
  const notify = (message) => { setNotice(message); window.setTimeout(() => setNotice(""), 2400); };
  const launch = (track) => {
    if (currentTrack?.id === track.id && isPlaying) pause();
    else { setCurrentTrack(track); play(); }
  };
  const playAll = () => {
    if (!displayFavorites.length) return;
    setQueue(displayFavorites);
    setCurrentTrack(displayFavorites[0]);
    play();
    notify("Vos favoris sont chargés dans la file");
  };
  const shareFavorites = async () => {
    const shareData = { title: "Mes favoris Audiva", text: "Découvrez ma sélection de favoris sur Audiva.", url: window.location.href };
    try {
      if (navigator.share) await navigator.share(shareData);
      else await navigator.clipboard?.writeText(`${shareData.text} ${shareData.url}`);
      notify("Lien de vos favoris copié");
    } catch (error) {
      if (error?.name !== "AbortError") notify("Partage indisponible pour le moment");
    }
  };

  return <main className="audiva-workspace audiva-favoris min-h-screen bg-[#060b18] pb-32 text-[#eff4ff] lg:flex">
    <div className="min-w-0 flex-1">
      <section className="audiva-theme-banner relative isolate min-h-[410px] overflow-hidden border-b border-white/[.07] bg-[#080e1b] px-5 pb-12 pt-12 sm:px-10 lg:px-14">
        <div className="absolute inset-0 opacity-72"><Image src="/favoris2.jpg" alt="" fill priority className="scale-[1.06] object-cover object-[center_63%]" /></div>
        <div className="absolute inset-0 bg-[radial-gradient(circle_at_70%_10%,rgba(81,124,255,.28),transparent_38%),linear-gradient(90deg,rgba(6,11,24,.93)_4%,rgba(6,11,24,.68)_48%,rgba(6,11,24,.24))]" />
        <div className="absolute inset-x-0 bottom-0 h-[84%] bg-gradient-to-b from-transparent via-[#060b18]/38 to-[#060b18]" />
        <div className="relative mx-auto flex max-w-[1500px] flex-col justify-end gap-7 min-h-[300px] sm:min-h-[340px] sm:flex-row sm:items-end sm:justify-between">
          <div className="flex items-end gap-5"><div className="grid h-28 w-28 shrink-0 place-items-center bg-[linear-gradient(145deg,#2e3a8e,#17254a_50%,#0d172c)] shadow-[0_18px_42px_rgba(0,0,0,.35)] sm:h-40 sm:w-40"><HugeiconsIcon icon={FavouriteIcon} size={55} strokeWidth={1.65} className="text-[#76eee9]" fill="rgba(114,238,231,.22)" /></div><div className="pb-1"><p className="text-[11px] font-bold uppercase tracking-[.16em] text-[#a6f6ef]">Votre collection</p><h1 className="mt-2 text-4xl font-semibold tracking-[-.055em] text-white sm:text-5xl">Mes favoris</h1><p className="mt-3 text-sm font-medium text-[#bdc9e6]">Enoch · <b className="text-white">{displayFavorites.length} titre{displayFavorites.length !== 1 ? "s" : ""}</b>{displayFavorites.length ? ` · ${formatTime(totalDuration)}` : ""}</p></div></div>
          <div className="flex flex-wrap gap-2"><CreatePlaylistButton className="rounded-full" /><button type="button" onClick={shareFavorites} className="inline-flex items-center gap-2 rounded-full border border-white/20 bg-white/[.08] px-4 py-2.5 text-sm font-bold text-white backdrop-blur transition hover:border-[#76eee9]/45 hover:bg-white/[.14]"><HugeiconsIcon icon={Share01Icon} size={18} strokeWidth={2.3} />Partager</button></div>
        </div>
      </section>
      {isPlaying && <div className="mx-auto w-full max-w-[1500px] px-4 pt-5 sm:px-7 xl:px-9"><NowPlayingStatus track={currentTrack} /></div>}

      <section className="mx-auto w-full max-w-[1500px] px-4 py-8 sm:px-7 xl:px-9">
        <section className="mb-10"><div className="flex items-end justify-between gap-4"><div><p className="text-[11px] font-bold uppercase tracking-[.15em] text-[#a6f6ef]">Playlists</p><h2 className="mt-2 text-2xl font-semibold text-white">Playlists favorites</h2><p className="mt-1 text-sm text-[#91a0bd]">Vos sélections enregistrées, avec votre playlist de titres favoris.</p></div><span className="text-xs font-bold text-[#91a0bd]">{visibleFavoritePlaylists.length} playlist{visibleFavoritePlaylists.length !== 1 ? "s" : ""}</span></div>{visibleFavoritePlaylists.length ? <div className="mt-5 grid gap-4 sm:grid-cols-2 xl:grid-cols-4">{visibleFavoritePlaylists.map((playlist) => <article key={playlist.id} className="group rounded-2xl overflow-hidden border border-white/[.08] bg-[#0a1221] p-3 transition hover:-translate-y-0.5 hover:border-[#76eee9]/35"><Link href={`/playlists/${playlist.id}`} className="relative block aspect-square overflow-hidden rounded-xl"><PochetteImage src={playlist.cover || "/hero-playlist.jpg"} alt="" fill sizes="260px" className="object-cover transition duration-500 group-hover:scale-105" /></Link><div className="mt-3 flex items-start gap-2"><Link href={`/playlists/${playlist.id}`} className="min-w-0 flex-1"><p className="truncate text-sm font-semibold text-white">{playlist.title}</p><p className="mt-1 truncate text-xs text-[#91a0bd]">{playlist.tracks?.length || 0} morceau{(playlist.tracks?.length || 0) > 1 ? "x" : ""}</p></Link>{playlist.id !== "audiva-liked-tracks" && <button type="button" onClick={() => togglePlaylistFavorite(playlist)} aria-label="Retirer des favoris" className="grid h-9 w-9 place-items-center text-[#76eee9] transition hover:bg-white/10"><HugeiconsIcon icon={FavouriteIcon} size={19} fill="currentColor" /></button>}</div></article>)}</div> : <div className="mt-5 border border-dashed border-white/15 bg-[#0a1221] px-5 py-8 text-sm text-[#91a0bd]">Ajoutez une playlist aux favoris depuis sa page de détail.</div>}</section>
        <div className="mb-5"><p className="text-[11px] font-bold uppercase tracking-[.15em] text-[#a6f6ef]">Morceaux</p><h2 className="mt-2 text-2xl font-semibold text-white">Morceaux favoris</h2></div>
        <div className="mb-6 flex flex-col gap-5 lg:flex-row lg:items-center lg:justify-between"><div className="flex flex-wrap items-center gap-3"><button type="button" disabled={!displayFavorites.length} onClick={playAll} className="inline-flex h-12 items-center gap-2 bg-[#76eee9] px-5 text-sm font-semibold text-[#ffffff] shadow-[0_8px_26px_rgba(114,238,231,.17)] transition hover:scale-[1.02] hover:bg-white active:scale-95 disabled:cursor-not-allowed disabled:opacity-40"><HugeiconsIcon icon={PlayIcon} size={20} fill="currentColor" />Tout écouter</button><button type="button" disabled={!displayFavorites.length} onClick={() => { displayFavorites.forEach(addToQueue); notify(`${displayFavorites.length} titres favoris ajoutés à la file d’attente`); }} className="inline-flex h-12 items-center gap-2 border border-white/12 bg-white/[.035] px-4 text-sm font-bold text-[#d7e1f5] transition hover:border-[#76eee9]/35 hover:bg-white/[.08] disabled:cursor-not-allowed disabled:opacity-40"><HugeiconsIcon icon={Queue01Icon} size={19} strokeWidth={2.2} />Ajouter à la file</button></div><div className="flex w-full items-center gap-2 lg:w-auto"><label className="flex h-11 min-w-0 flex-1 items-center gap-2 border border-white/10 bg-[#0c1425] px-3 text-[#91a0bf] transition focus-within:border-[#76eee9]/50 lg:w-64"><HugeiconsIcon icon={Search01Icon} size={18} strokeWidth={2.2} /><input value={query} onChange={(event) => setQuery(event.target.value)} placeholder="Rechercher dans vos favoris" className="min-w-0 flex-1 bg-transparent text-sm text-white outline-none placeholder:text-[#71809d]" /></label><select value={sort} onChange={(event) => setSort(event.target.value)} aria-label="Trier les favoris" className="h-11 border border-white/10 bg-[#0c1425] px-3 text-xs font-bold text-[#c7d2e7] outline-none transition hover:border-[#76eee9]/40">{Object.entries(sortOptions).map(([value, label]) => <option key={value} value={value}>{label}</option>)}</select></div></div>
        {displayFavorites.length ? <div className="rounded-2xl overflow-hidden border border-white/[.08] bg-[#0a1221]"><div className="grid grid-cols-[32px_minmax(200px,1.5fr)_minmax(120px,1fr)_68px_34px] border-b border-white/[.08] px-4 py-3 text-[10px] font-bold uppercase tracking-[.15em] text-[#72809d]"><span>#</span><span>Titre</span><span className="hidden sm:block">Album</span><span>Durée</span><span /></div>{displayFavorites.map((track, index) => <FavoriteRow key={track.id} track={track} currentTrack={currentTrack} index={index} lastRow={index === displayFavorites.length - 1} active={isSameTrack(currentTrack, track) && isPlaying} menuOpen={menuId === track.id} onPlay={() => launch(track)} onToggleLike={() => { toggleLike(track); notify("Titre retiré de vos favoris"); }} onQueue={() => { addToQueue(track); notify(`${track.title} ajouté à la file d’attente`); }} onMenu={() => setMenuId(menuId === track.id ? null : track.id)} onMenuClose={() => setMenuId(null)} onArtist={() => router.push(`/recherche?q=${encodeURIComponent(track.artist)}`)} />)}</div> : <EmptyFavorites onDiscover={() => router.push("/decouverte")} />}
      </section>
    </div>
    {notice ? <div role="status" className="fixed bottom-24 right-5 z-[70] flex max-w-[calc(100vw-24px)] items-center gap-3 border border-[#76eee9]/30 bg-[#112139] px-4 py-3 pr-2 text-sm font-bold text-[#c8fffb] shadow-lg"><span>{notice}</span><button type="button" onClick={() => setNotice("")} aria-label="Fermer le message" className="grid h-7 w-7 shrink-0 place-items-center rounded-full hover:bg-white/10"><HugeiconsIcon icon={Cancel01Icon} size={16}/></button></div> : null}
  </main>;
}

function FavoriteRow({ track, currentTrack, index, lastRow, active, menuOpen, onPlay, onToggleLike, onQueue, onMenu, onMenuClose, onArtist }) {
  const duration = formatTrackDuration(track.duration);
  const cover = (active && getTrackCover(currentTrack)) || getTrackCover(track);
  return <div draggable onDragStart={event => startTrackDrag(event, track)} className={`group grid grid-cols-[32px_minmax(200px,1.5fr)_minmax(120px,1fr)_68px_34px] items-center px-4 py-2.5 transition hover:bg-white/[.055] ${active ? "bg-[#11284a]/65" : ""}`}><span className={`grid min-h-6 place-items-center text-sm font-bold ${active ? "text-[#76eee9]" : "text-[#7886a3]"}`}>{active ? <PlayingIndicator /> : index + 1}</span><button type="button" onClick={onPlay} className="flex min-w-0 items-center gap-3 text-left"><span className="relative h-11 w-11 shrink-0 overflow-hidden rounded-md border border-black/10 bg-[#142345]"><PochetteImage src={cover} alt={`Pochette de ${track.title}`} fill sizes="44px" className="object-cover" />{active ? <span className="absolute bottom-1 right-1 grid h-5 w-5 place-items-center rounded-full border border-white/25 bg-[#071326]/90 shadow"><PlayingIndicator /></span> : <span className="absolute inset-0 grid place-items-center bg-black/45 opacity-0 transition group-hover:opacity-100"><HugeiconsIcon icon={PlayIcon} size={18} fill="currentColor" /></span>}</span><span className="min-w-0"><span className={`block truncate text-sm font-bold ${active ? "text-[#76eee9]" : "text-white"}`}>{track.title}</span><span className="mt-0.5 block truncate text-xs text-[#91a0bd]">{track.artist}</span>{active && <span className="mt-1 inline-flex items-center gap-1.5 text-[10px] font-bold uppercase tracking-[.08em] text-[#76eee9]"><PlayingIndicator />En cours de lecture</span>}</span></button><button type="button" onClick={onArtist} className="hidden truncate text-left text-xs font-medium text-[#9caac4] transition hover:text-[#76eee9] sm:block">{track.album}</button><span className="text-xs font-medium text-[#8492ad]">{duration}</span><div className="relative flex justify-end"><button type="button" onClick={onMenu} aria-label={`Actions pour ${track.title}`} className="grid h-8 w-8 place-items-center text-[#94a2bd] opacity-0 transition hover:bg-white/10 hover:text-white group-hover:opacity-100 focus:opacity-100"><HugeiconsIcon icon={MoreHorizontalIcon} size={19} strokeWidth={2.3} /></button>{menuOpen ? <div className={`absolute right-0 z-20 w-48 border border-white/12 bg-[#151d2d] py-1.5 shadow-lg ${lastRow ? "bottom-9" : "top-9"}`}><button type="button" onClick={() => { onQueue(); onMenuClose(); }} className="flex w-full items-center gap-2 px-3 py-2.5 text-left text-xs font-bold text-[#d8e0f0] hover:bg-white/[.07]"><HugeiconsIcon icon={Queue01Icon} size={17} />Ajouter à la file</button><button type="button" onClick={() => { onToggleLike(); onMenuClose(); }} className="flex w-full items-center gap-2 px-3 py-2.5 text-left text-xs font-bold text-rose-200 hover:bg-rose-400/10"><HugeiconsIcon icon={FavouriteIcon} size={17} fill="currentColor" />Retirer des favoris</button></div> : null}</div></div>;
}

function EmptyFavorites({ onDiscover }) {
  return <div className="border border-dashed border-white/15 bg-[#0a1221] px-6 py-20 text-center"><div className="mx-auto grid h-16 w-16 place-items-center bg-[#76eee9]/10 text-[#76eee9]"><HugeiconsIcon icon={FavouriteIcon} size={32} strokeWidth={1.8} /></div><h2 className="mt-5 text-xl font-semibold text-white">Vos favoris vous attendent</h2><p className="mx-auto mt-2 max-w-md text-sm leading-6 text-[#91a0bd]">Ajoutez un morceau depuis une découverte, un album ou le lecteur pour construire votre collection personnelle.</p><button type="button" onClick={onDiscover} className="mt-6 inline-flex items-center gap-2 bg-[#76eee9] px-5 py-3 text-sm font-semibold text-[#ffffff] transition hover:scale-[1.03] hover:bg-white"><HugeiconsIcon icon={Add01Icon} size={18} strokeWidth={2.5} />Découvrir des morceaux</button></div>;
}
