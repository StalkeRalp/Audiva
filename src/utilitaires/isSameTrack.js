function clean(value) {
  return String(value || "").trim().toLocaleLowerCase("fr");
}

export function isSameTrack(first, second) {
  if (!first || !second) return false;
  if (first.id != null && second.id != null && String(first.id) === String(second.id)) return true;
  if (first.providerId && second.providerId && first.providerId === second.providerId) {
    return !first.provider || !second.provider || first.provider === second.provider;
  }
  if (first.uri && second.uri && first.uri === second.uri) return true;

  const titleMatches = clean(first.title) && clean(first.title) === clean(second.title);
  const artistMatches = clean(first.artist) && clean(first.artist) === clean(second.artist);
  return Boolean(titleMatches && artistMatches);
}
