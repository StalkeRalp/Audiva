import { Geist, Geist_Mono } from "next/font/google";
import localFont from "next/font/local";
import { cookies } from "next/headers";
import { BarreSuperieure } from "@/composants/layout/BarreSuperieure";
import { LecteurPersistant } from "@/composants/layout/LecteurPersistant";
import { ApplicationShell } from "@/composants/layout/ApplicationShell";
import { NavigationProgress } from "@/composants/layout/NavigationProgress";
import AuthProvider from "@/domaines/authentification/composants/AuthProvider";
import AuthInteractionGate from "@/domaines/authentification/composants/AuthInteractionGate";
import OfflineSupport from "@/composants/layout/OfflineSupport";
import KeyboardShortcuts from "@/composants/layout/KeyboardShortcuts";
import LikedTracksPlaylistSync from "@/domaines/playlists/composants/LikedTracksPlaylistSync";
import ThemeProvider from "@/composants/layout/ThemeProvider";
import { getSiteOrigin } from "./seo";
import "./globals.css";

const geistSans = Geist({
  variable: "--font-geist-sans",
  subsets: ["latin"],
});

const geistMono = Geist_Mono({
  variable: "--font-geist-mono",
  subsets: ["latin"],
});

const limelight = localFont({
  src: "../../Limelight/Limelight-Regular.ttf",
  variable: "--font-limelight",
  display: "swap",
  weight: "400",
});

const geologica = localFont({
  src: "../../Geologica/static/Geologica-Regular.ttf",
  variable: "--font-geologica",
  display: "swap",
  weight: "400",
});

export const metadata = {
  metadataBase: new URL(getSiteOrigin()),
  title: "Audiva — Écoute, découverte et partage musical",
  description: "Audiva réunit écoute musicale, découverte, bibliothèque personnelle et partage dans une seule expérience.",
  applicationName: "Audiva",
  category: "music",
  creator: "Audiva",
  publisher: "Audiva",
  alternates: { canonical: "/" },
  openGraph: {
    type: "website",
    locale: "fr_FR",
    siteName: "Audiva",
    title: "Audiva — Écoute, découverte et partage musical",
    description: "Écoutez, explorez et partagez votre musique dans Audiva.",
    images: [{ url: "/hero-tendances.jpg", width: 1920, height: 1080, alt: "Audiva, votre espace musical" }],
  },
  twitter: {
    card: "summary_large_image",
    title: "Audiva — Écoute, découverte et partage musical",
    description: "Écoutez, explorez et partagez votre musique dans Audiva.",
    images: ["/hero-tendances.jpg"],
  },
  robots: {
    index: false,
    follow: false,
    googleBot: { index: false, follow: false, noimageindex: true },
  },
  icons: { icon: "/icons/audiva-192.png", apple: "/icons/audiva-192.png" },
};

export default async function RootLayout({ children }) {
  const cookieStore = await cookies();
  const initialTheme = cookieStore.get("audiva-color-theme")?.value === "apple" ? "apple" : "audiva";
  return (
    <html lang="fr" data-theme={initialTheme} suppressHydrationWarning className={`${geistSans.variable} ${geistMono.variable} ${limelight.variable} ${geologica.variable} h-full antialiased`}>
      <head>
        <meta name="mobile-web-app-capable" content="yes" />
        <meta name="apple-mobile-web-app-capable" content="yes" />
        <meta name="apple-mobile-web-app-title" content="Audiva" />
        <meta name="apple-mobile-web-app-status-bar-style" content="black-translucent" />
        <meta name="theme-color" content="#060b18" />
        <link rel="apple-touch-icon" href="/icons/audiva-192.png" />
        <script dangerouslySetInnerHTML={{ __html: `window.__audivaInstallPrompt=null;window.__audivaInstalled=false;window.addEventListener("beforeinstallprompt",function(event){event.preventDefault();window.__audivaInstallPrompt=event;window.dispatchEvent(new Event("audiva-install-available"));});window.addEventListener("appinstalled",function(){window.__audivaInstallPrompt=null;window.__audivaInstalled=true;});` }} />
        <script dangerouslySetInnerHTML={{ __html: `try { var savedTheme = localStorage.getItem("audiva-color-theme"); if (savedTheme === "apple" || (!savedTheme && document.cookie.split("; ").includes("audiva-color-theme=apple"))) document.documentElement.dataset.theme = "apple"; else document.documentElement.dataset.theme = "audiva"; } catch {}` }} />
        <link rel="stylesheet" href="https://cdn-uicons.flaticon.com/3.0.0/uicons-regular-rounded/css/uicons-regular-rounded.css" />
      </head>
      <body className="min-h-full bg-black text-slate-100"><ThemeProvider /><AuthProvider><OfflineSupport /><NavigationProgress /><AuthInteractionGate /><LikedTracksPlaylistSync /><BarreSuperieure /><ApplicationShell>{children}</ApplicationShell><LecteurPersistant /><KeyboardShortcuts /></AuthProvider></body>
    </html>
  );
}
