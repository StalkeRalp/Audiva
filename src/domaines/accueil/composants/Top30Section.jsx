"use client";

import { useState } from "react";
import { useLecteurStore } from "@/domaines/lecteur/stores/lecteurStore";
import TrackRow from "@/composants/metier/TrackRow";
import SectionHeader from "@/composants/ui/SectionHeader";

export default function Top30Section({ tracks }) {
  const [showAll, setShowAll] = useState(false);
  const tracksWithRanking = tracks.slice(0, 30).map(track => ({ ...track, cover: track.cover || "/placeholders/audio-cover.svg", position: null, ranking: 0 }));
  const visibleTracks = showAll ? tracksWithRanking : tracksWithRanking.slice(0, 6);

  return (
    <section className="mt-12">
      <SectionHeader
        title="Top 30 Classement"
        subtitle="Votre top Spotify, puis vos écoutes Audiva et votre bibliothèque"
        href="/statistiques"
      />
      
      <div className="home-top30-list overflow-hidden rounded-2xl border border-white/10 bg-gradient-to-b from-white/8 via-white/3 to-transparent backdrop-blur-sm">
        <div className="divide-y divide-white/5">
          {visibleTracks.map((track, index) => (
            <TrackRow
              key={track.id}
              track={track}
              index={index}
              position={track.position}
              ranking={track.ranking}
              onClick={() => { const player = useLecteurStore.getState(); player.setCurrentTrack(track); player.play(); }}

            />
          ))}
        </div>
        {tracksWithRanking.length > 6 && <button type="button" className="home-top30-toggle" aria-expanded={showAll} onClick={() => setShowAll(value => !value)}>{showAll ? "Réduire le classement" : `Afficher les ${tracksWithRanking.length} titres`}</button>}
      </div>
    </section>
  );
}
