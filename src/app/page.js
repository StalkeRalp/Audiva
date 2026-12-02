import SplashScreen from "@/domaines/accueil/composants/SplashScreen";
import localFont from "next/font/local";
import { getSiteOrigin } from "./seo";

const bungee = localFont({
  src: "../../Bungee/Bungee-Regular.ttf",
  variable: "--font-bungee",
  display: "swap",
  weight: "400",
});

const siteOrigin = getSiteOrigin();

export const metadata = {
  alternates: { canonical: "/" },
  title: "Audiva — Votre musique, à votre façon",
  description: "Découvrez Audiva : écoutez votre musique, explorez de nouveaux titres, retrouvez votre bibliothèque et partagez vos découvertes.",
  applicationName: "Audiva",
  openGraph: {
    url: "/",
    title: "Audiva — Votre musique, à votre façon",
    description: "Écoutez votre musique, explorez de nouveaux titres et partagez vos découvertes avec Audiva.",
    siteName: "Audiva",
    type: "website",
    locale: "fr_FR",
    images: [{ url: "/hero-tendances.jpg", width: 1920, height: 1080, alt: "Audiva — votre musique, à votre façon" }],
  },
  twitter: {
    card: "summary_large_image",
    title: "Audiva — Votre musique, à votre façon",
    description: "Écoutez votre musique, explorez de nouveaux titres et partagez vos découvertes avec Audiva.",
    images: ["/hero-tendances.jpg"],
  },
  robots: { index: true, follow: true, googleBot: { index: true, follow: true, "max-image-preview": "large", "max-snippet": -1, "max-video-preview": -1 } },
};

export default function LandingPage() {
  const structuredData = {
    "@context": "https://schema.org",
    "@type": "WebApplication",
    name: "Audiva",
    url: `${siteOrigin}/`,
    description: "Une expérience musicale pour écouter, découvrir et partager ses titres préférés.",
    applicationCategory: "MultimediaApplication",
    operatingSystem: "Web",
    image: `${siteOrigin}/hero-tendances.jpg`,
    inLanguage: "fr-FR",
  };

  return <>
    <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(structuredData).replace(/</g, "\\u003c") }} />
    <SplashScreen bungeeClassName={bungee.variable} />
  </>;
}
