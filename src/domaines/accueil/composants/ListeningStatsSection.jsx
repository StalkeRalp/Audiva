"use client";

import { useLecteurControlsStore } from "@/domaines/lecteur/stores/lecteurStore";
import { HugeiconsIcon } from "@hugeicons/react";
import { FavouriteIcon, Queue02Icon, MusicNote01Icon, StarIcon, ChartLineData01Icon } from "@hugeicons/core-free-icons";

export default function ListeningStatsSection({ topArtist, topGenre }) {
  const { likedTracks, queue } = useLecteurControlsStore();

  const stats = [
    { label: "Chansons aimées", value: likedTracks.filter(t => !/soundhelix\.com/i.test(t.streamUrl || "")).length, icon: FavouriteIcon },
    { label: "Chansons dans la queue", value: queue.filter(t => !/soundhelix\.com/i.test(t.streamUrl || "")).length, icon: Queue02Icon },
    { label: "Genre favori", value: topGenre, icon: MusicNote01Icon },
    { label: "Artiste top", value: topArtist, icon: StarIcon },
  ];

  return (
    <section className="home-listening-stats mt-12">
      <h2 className="home-listening-stats-title mb-4 flex items-center gap-3 text-2xl font-bold tracking-tight text-white sm:text-3xl">
        <HugeiconsIcon icon={ChartLineData01Icon} size={27} strokeWidth={2.25} />
        Vos statistiques d&apos;écoute
      </h2>

      <div className="home-listening-stats-frame grid grid-cols-2 overflow-hidden rounded-2xl border border-white/10 bg-gradient-to-br from-white/5 to-white/[.02] backdrop-blur-sm lg:grid-cols-4">
        {stats.map((stat) => (
          <div
            key={stat.label}
            className="home-listening-stat flex min-w-0 items-center gap-3 p-4 transition hover:bg-white/[.04] sm:gap-4 sm:p-5"
          >
            <span className="home-listening-stat-icon grid h-10 w-10 shrink-0 place-items-center rounded-xl bg-[#72eee7]/10 text-[#72eee7] sm:h-11 sm:w-11"><HugeiconsIcon icon={stat.icon} size={22} strokeWidth={2.2} /></span>
            <span className="min-w-0">
              <span className="home-listening-stat-label block truncate text-xs font-semibold uppercase tracking-wide text-white/65">{stat.label}</span>
              <span className="home-listening-stat-value mt-1 block truncate text-base font-bold text-[#72eee7] sm:text-lg">{stat.value}</span>
            </span>
          </div>
        ))}
      </div>
    </section>
  );
}
