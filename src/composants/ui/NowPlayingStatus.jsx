import { PlayingIndicator } from "@/composants/ui/PlayingIndicator";
import { PochetteImage } from "@/composants/ui/PochetteImage";
import { getTrackCover } from "@/utilitaires/getTrackCover";

export function NowPlayingStatus({ track }) {
  if (!track) return null;
  return <aside className="audiva-now-playing" role="status" aria-live="polite">
    <span className="audiva-now-playing__art"><PochetteImage src={getTrackCover(track)} alt={`Pochette de ${track.title || "titre en cours"}`} fill sizes="38px" className="object-cover" /></span>
    <PlayingIndicator />
    <span className="audiva-now-playing__label">EN LECTURE</span>
    <span className="audiva-now-playing__copy"><strong>{track.title || "Titre en cours"}</strong><small>{track.artist || "Audiva"}</small></span>
  </aside>;
}
