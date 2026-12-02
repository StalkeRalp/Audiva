"use client";

import { useEffect, useRef, useState, useSyncExternalStore } from "react";
import { HugeiconsIcon } from "@hugeicons/react";
import { Cancel01Icon, Download01Icon, Tick02Icon } from "@hugeicons/core-free-icons";

function isStandalone() {
  return window.__audivaInstalled === true || window.matchMedia?.("(display-mode: standalone)").matches || window.navigator.standalone === true;
}

function subscribeInstalled(callback) {
  const displayMode = window.matchMedia?.("(display-mode: standalone)");
  window.addEventListener("appinstalled", callback);
  displayMode?.addEventListener?.("change", callback);
  return () => {
    window.removeEventListener("appinstalled", callback);
    displayMode?.removeEventListener?.("change", callback);
  };
}

function manualInstallGuide() {
  const ua = navigator.userAgent;
  const ios = /iPad|iPhone|iPod/.test(ua) || (navigator.platform === "MacIntel" && navigator.maxTouchPoints > 1);
  const safari = /Safari/i.test(ua) && !/(CriOS|FxiOS|EdgiOS|OPiOS)/i.test(ua);
  if (!window.isSecureContext) return { title: "Connexion sécurisée requise", steps: ["Ouvrez Audiva avec son adresse HTTPS. L’installation est autorisée sur HTTPS ou localhost."] };
  if (ios) return { title: "Ajouter Audiva à l’écran d’accueil", steps: safari ? ["Touchez Partager dans Safari.", "Choisissez « Sur l’écran d’accueil ».", "Touchez « Ajouter ». "] : ["Ouvrez cette page dans Safari.", "Touchez Partager, puis « Sur l’écran d’accueil ».", "Confirmez avec « Ajouter ». "] };
  if (/Android/i.test(ua)) return { title: "Installer Audiva sur cet appareil", steps: ["Ouvrez le menu ⋮ de votre navigateur.", "Choisissez « Installer l’application » ou « Ajouter à l’écran d’accueil ».", "Confirmez l’installation."] };
  return { title: "Installer Audiva", steps: ["Ouvrez le menu de votre navigateur.", "Choisissez « Installer Audiva » ou « Installer cette application ».", "Confirmez. Audiva sera ajoutée à vos applications."] };
}

export function InstallPWAButton() {
  const installEvent = useRef(null);
  const isInstalled = useSyncExternalStore(subscribeInstalled, isStandalone, () => false);
  const [guide, setGuide] = useState(null);
  const [notice, setNotice] = useState("");

  useEffect(() => {
    const onInstallAvailable = () => { installEvent.current = window.__audivaInstallPrompt || null; };
    const onInstalled = () => {
      installEvent.current = null;
      setNotice("Audiva est installée et prête depuis votre écran d’accueil.");
    };
    onInstallAvailable();
    window.addEventListener("audiva-install-available", onInstallAvailable);
    window.addEventListener("appinstalled", onInstalled);
    return () => {
      window.removeEventListener("audiva-install-available", onInstallAvailable);
      window.removeEventListener("appinstalled", onInstalled);
    };
  }, []);

  const install = async () => {
    if (isStandalone()) {
      setNotice("Audiva est déjà installée sur cet appareil.");
      return;
    }

    const promptEvent = installEvent.current || window.__audivaInstallPrompt;
    if (!promptEvent) {
      setNotice("");
      setGuide(manualInstallGuide());
      return;
    }

    try {
      installEvent.current = null;
      window.__audivaInstallPrompt = null;
      await promptEvent.prompt();
      const { outcome } = await promptEvent.userChoice;
      if (outcome === "accepted") setNotice("Installation lancée. Audiva sera disponible depuis vos applications.");
      else setNotice("Installation annulée. Tu peux la relancer depuis le bouton Installer.");
    } catch {
      setGuide(manualInstallGuide());
    }
  };

  const confirmGuide = async () => {
    if (installEvent.current || window.__audivaInstallPrompt) {
      setGuide(null);
      await install();
      return;
    }
    setGuide(null);
    setNotice("Ce navigateur ne permet pas de lancer l’installation depuis cette fenêtre. Ouvre son menu et choisis « Installer Audiva » ou « Ajouter à l’écran d’accueil ». ");
  };

  return (
    <>
      <button
        type="button"
        onClick={install}
        aria-label={isInstalled ? "Audiva est installée" : "Installer Audiva"}
        aria-haspopup="dialog"
        className="flex h-10 items-center gap-2 rounded-full border border-[#76eee9]/20 bg-[#76eee9]/[.07] px-3 text-xs font-bold text-[#bffffa] transition hover:border-[#76eee9]/50 hover:bg-[#76eee9]/[.14] hover:text-white focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#76eee9]/60"
      >
        <HugeiconsIcon icon={isInstalled ? Tick02Icon : Download01Icon} size={18} strokeWidth={1.8} />
        <span className="hidden min-[380px]:inline">{isInstalled ? "Installée" : "Installer"}</span>
      </button>
      {guide ? <div className="audiva-install-backdrop fixed inset-0 z-[160] grid place-items-center bg-black/65 p-4 backdrop-blur-sm" onMouseDown={(event) => { if (event.target === event.currentTarget) setGuide(null); }}>
        <section role="dialog" aria-modal="true" aria-labelledby="pwa-install-title" className="audiva-install-dialog relative w-full max-w-md border border-white/10 bg-[#0c1424] p-6 text-white shadow-2xl shadow-black/50 sm:p-7">
          <button type="button" onClick={() => setGuide(null)} aria-label="Fermer" className="audiva-install-close absolute right-4 top-4 grid h-9 w-9 place-items-center text-[#aab8d2] transition hover:bg-white/10 hover:text-white"><HugeiconsIcon icon={Cancel01Icon} size={19} /></button>
          <div className="audiva-install-icon mb-5 grid h-12 w-12 place-items-center border border-[#76eee9]/20 bg-[#76eee9]/10 text-[#bffffa]"><HugeiconsIcon icon={Download01Icon} size={23} /></div>
          <h2 id="pwa-install-title" className="pr-9 text-xl font-semibold tracking-tight">{guide.title}</h2>
          <ol className="audiva-install-steps mt-5 space-y-3 text-sm leading-6 text-[#c4cee0]">{guide.steps.map((step, index) => <li key={step} className="flex gap-3"><span className="audiva-install-step-number grid h-6 w-6 shrink-0 place-items-center border border-white/10 bg-white/[.04] text-xs font-bold text-[#bffffa]">{index + 1}</span><span>{step}</span></li>)}</ol>
          <button type="button" onClick={confirmGuide} className="audiva-install-confirm mt-7 h-11 w-full bg-[#76eee9] text-sm font-semibold text-[#071622] transition hover:bg-white">Compris</button>
        </section>
      </div> : null}
      {notice ? <div role="status" className="audiva-pwa-notice fixed bottom-5 left-1/2 z-[160] flex w-[min(440px,calc(100vw-24px))] -translate-x-1/2 items-center gap-3 border border-white/10 bg-[#0c1424] p-4 text-sm text-[#dce5fa] shadow-2xl shadow-black/40"><HugeiconsIcon icon={isInstalled ? Tick02Icon : Download01Icon} size={19} className="audiva-pwa-notice-icon shrink-0 text-[#bffffa]" /><span className="flex-1">{notice}</span><button type="button" onClick={() => setNotice("")} aria-label="Fermer le message" className="audiva-pwa-notice-close grid h-8 w-8 shrink-0 place-items-center text-[#aab8d2] hover:bg-white/10"><HugeiconsIcon icon={Cancel01Icon} size={17} /></button></div> : null}
    </>
  );
}
