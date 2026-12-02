import { getSiteOrigin } from "./seo";

export default function robots() {
  return {
    rules: {
      userAgent: "*",
      allow: "/",
      disallow: [
        "/accueil",
        "/albums",
        "/amis",
        "/api",
        "/auth",
        "/authentification",
        "/bibliotheque",
        "/chat",
        "/favoris",
        "/historique",
        "/i",
        "/lecteur",
        "/notifications",
        "/parametres",
        "/playlists",
        "/recherche",
        "/spotify",
        "/statistiques",
      ],
    },
    sitemap: `${getSiteOrigin()}/sitemap.xml`,
  };
}
