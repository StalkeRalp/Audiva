"use client";

import { useRouter } from "next/navigation";
import Carousel from "@/composants/ui/Carousel";
import PlaylistCard from "@/composants/metier/PlaylistCard";
import SectionHeader from "@/composants/ui/SectionHeader";
import CreatePlaylistButton from "@/domaines/playlists/composants/CreatePlaylistButton";

export default function TopPlaylistsSection({ playlists }) {
  const router = useRouter();
  return (
    <section className="home-playlists-section mt-12">
      <div className="home-playlists-heading flex items-end justify-between gap-4">
        <div className="min-w-0 flex-1"><SectionHeader title="Top Playlists" subtitle="Vos playlists Audiva et Spotify" href="/bibliotheque?vue=playlists" /></div>
        <div className="home-playlists-create mb-6 shrink-0"><CreatePlaylistButton /></div>
      </div>
      
      <Carousel itemsPerView={4} gap="gap-4">
        {playlists.map((playlist) => (
          <div key={playlist.id} className="flex-shrink-0 w-60">
            <PlaylistCard
              playlist={playlist}
              onClick={() => {
                router.push(`/playlists/${encodeURIComponent(playlist.id)}`);
              }}
            />
          </div>
        ))}
      </Carousel>
    </section>
  );
}
