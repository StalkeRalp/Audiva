"use client";

import { useEffect } from "react";
import { useLecteurStore } from "@/domaines/lecteur/stores/lecteurStore";
import { usePlaylistsStore } from "@/domaines/playlists/stores/playlistsStore";

export default function LikedTracksPlaylistSync() {
  useEffect(() => {
    const sync = () => usePlaylistsStore.getState().syncLikedTracksPlaylist(useLecteurStore.getState().likedTracks);
    sync();
    return useLecteurStore.subscribe((state, previous) => {
      if (state.likedTracks !== previous.likedTracks) sync();
    });
  }, []);

  return null;
}
