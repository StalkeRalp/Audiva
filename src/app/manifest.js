export default function manifest() {
  return {
    id: "/",
    name: "Audiva — votre univers musical",
    short_name: "Audiva",
    description: "Votre musique, votre bibliothèque et vos découvertes réunies dans Audiva.",
    start_url: "/",
    scope: "/",
    lang: "fr",
    display: "standalone",
    display_override: ["standalone", "minimal-ui", "browser"],
    orientation: "any",
    background_color: "#060b18",
    theme_color: "#060b18",
    icons: [
      { src: "/icons/audiva-192.png", sizes: "192x192", type: "image/png", purpose: "any" },
      { src: "/icons/audiva-512.png", sizes: "512x512", type: "image/png", purpose: "any" },
    ],
  };
}
