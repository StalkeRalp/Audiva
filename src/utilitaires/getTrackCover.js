export function getTrackCover(track) {
  const candidates = [
    track?.cover,
    track?.image,
    track?.albumCover,
    track?.albumImage,
    track?.album?.images?.[0]?.url,
    track?.album?.image,
  ];
  const usable = candidates.filter(value => typeof value === "string" && value.trim() && value !== "[object Object]");
  return usable.find(value => !value.includes("/placeholders/audio-cover.svg")) || usable[0] || null;
}
