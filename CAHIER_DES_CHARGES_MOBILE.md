# Cahier des charges — Audiva Mobile

**Version :** 1.0 · **Date :** 17 novembre 2026  
**Objet :** définir une version mobile d’Audiva cohérente avec l’application Web, enrichie par l’accès aux dossiers musicaux, le cast et la reconnaissance de morceaux.

## 1. Vision du produit

Audiva Mobile doit permettre de retrouver sur téléphone l’expérience Audiva Web : écouter, organiser, découvrir et partager sa musique, gérer ses amis et discussions, consulter ses paroles et statistiques, et retrouver ses réglages sur plusieurs appareils.

L’application doit fonctionner avec ou sans connexion. Les fichiers audio importés restent sur l’appareil. Les données de compte peuvent être synchronisées avec Supabase selon les réglages et autorisations de l’utilisateur.

## 2. Plateformes et périmètre

- **Android et iOS :** application mobile installable, avec accès natif aux fichiers et aux fonctions de cast/reconnaissance qui ne sont pas disponibles de façon uniforme dans un navigateur.
- **Web mobile / PWA :** version responsive conservant les fonctions accessibles au navigateur. Elle ne doit pas prétendre disposer d’un accès permanent à tous les dossiers ou à toutes les fonctions système.
- **Ordinateur :** conserver l’application Web, avec cast compatible avec le navigateur et les récepteurs pris en charge.

Les fonctions système seront ajoutées à l’application Web existante via une couche mobile (par exemple Capacitor et des modules natifs ciblés), sans remplacer le lecteur Web ni casser les parcours actuels.

## 3. Identité visuelle et palette

L’application reprend les deux thèmes déjà disponibles dans Audiva. Les composants mobiles doivent utiliser les variables de thème existantes plutôt que définir des couleurs isolées.

| Rôle | Thème Audiva | Thème Apple |
|---|---|---|
| Fond principal | Bleu nuit profond, dérivé de `#07101e` | Gris clair neutre, dérivé de `#f4f5f7` |
| Surface / carte | Bleu nuit légèrement relevé, dérivé de `#0b1730` | Blanc doux, dérivé de `#ffffff` |
| Accent | Turquoise Audiva, dérivé de `#76eee9` | Accent discret et lisible, cohérent avec les tokens Apple existants |
| Texte principal | Blanc cassé, dérivé de `#eff4ff` | Noir doux, dérivé de `#202630` |
| Texte secondaire | Bleu gris, dérivé de `#aebbd7` | Gris ardoise, dérivé de `#657181` |
| États | Succès, avertissement et erreur avec contraste AA | Mêmes états adaptés aux surfaces claires |

La palette personnalisée de l’utilisateur, si elle est activée, doit s’appliquer aux surfaces et accents sans réduire le contraste. Le choix du thème est conservé après fermeture et réouverture de l’application.

## 4. Fonctions à retrouver depuis la version Web

La version mobile doit couvrir les parcours existants, avec navigation adaptée au téléphone :

- Accueil, découverte personnalisée, tendances et recherche avec suggestions.
- Lecture, pause, précédent/suivant, seek, volume, file d’attente, paroles synchronisées, favoris et mix automatique.
- Bibliothèque, albums, artistes, playlists, favoris, historique et statistiques.
- Comptes, profil, amis, invitations, notifications, conversations, partage de morceaux/playlists et gestion des messages.
- Thèmes Audiva/Apple, réglages du lecteur, confidentialité et raccourcis adaptés au clavier lorsqu’un clavier est connecté.
- Persistance locale des titres, playlists, favoris, paroles déjà récupérées et réglages. Les données cloud se synchronisent à la reconnexion.

La navigation mobile utilise une barre inférieure pour les destinations principales et un menu « Plus » pour les autres pages. Les actions de lecture restent accessibles depuis un mini-lecteur fixé en bas.

### Spotify

La connexion Spotify et la lecture Spotify doivent respecter les droits et limitations du compte, du SDK et de l’offre Spotify. Les fonctions locales d’Audiva restent utilisables sans compte Spotify Premium. L’application doit expliquer clairement, au moment de l’action, lorsqu’une fonction de lecture Spotify dépend du compte ou du service. Les fichiers locaux ne doivent jamais être envoyés à Spotify ou Supabase.

## 5. Bibliothèque musicale et accès aux dossiers

### Parcours utilisateur

Remplacer l’action principale « Importer » par **« Ajouter de la musique »**, avec deux choix :

1. **Choisir des fichiers** : sélection ponctuelle de morceaux.
2. **Choisir un dossier** : autoriser Audiva à parcourir un dossier choisi par l’utilisateur, par exemple Musique, Téléchargements ou un dossier personnalisé.

Après sélection, Audiva indexe les formats pris en charge, lit les métadonnées locales disponibles (titre, artiste, album, durée, numéro de piste, pochette intégrée), déduplique les morceaux, puis propose d’ajouter les titres à la bibliothèque ou de créer une playlist à partir du dossier.

### Permissions et persistance

- **Android natif :** utiliser le Storage Access Framework pour laisser l’utilisateur choisir des fichiers ou un dossier. Mémoriser l’autorisation persistante quand le système la fournit. La sélection d’un dossier ne donne accès qu’à ce dossier et aux sous-dossiers autorisés.
- **iOS natif :** utiliser le sélecteur de documents pour les fichiers/dossiers et conserver un bookmark d’accès sécurisé lorsque disponible. Réafficher une action « Réautoriser » si l’accès devient invalide.
- **PWA :** utiliser uniquement les sélecteurs et API réellement pris en charge par le navigateur. En l’absence de sélection durable de dossier, proposer la sélection multiple de fichiers et expliquer cette limite.
- L’utilisateur peut retirer un dossier suivi, actualiser son index, ignorer des sous-dossiers et choisir les extensions à analyser.
- Audiva conserve les métadonnées et références nécessaires localement ; les fichiers audio restent dans leur emplacement d’origine. Une option « copier dans Audiva » peut être proposée séparément, sans être le comportement par défaut.
- La suppression d’un titre de la bibliothèque ne supprime jamais le fichier original sans confirmation explicite.

### Formats et performances

Prendre en charge au minimum MP3, AAC/M4A, WAV, FLAC et Ogg/Opus selon les capacités de décodage de l’appareil. Indexer en arrière-plan avec progression, annulation, reprise et traitement par lots. Les fichiers illisibles ou protégés sont signalés sans interrompre le reste de l’analyse.

## 6. Cast et lecture sur écran externe

### Deux fonctions à distinguer

- **Caster un morceau ou une vidéo Audiva** : envoyer le média et ses métadonnées vers un récepteur compatible. Le téléphone reste une télécommande (lecture, pause, volume, position et déconnexion).
- **Recopie d’écran** : utiliser uniquement les fonctions système prises en charge par l’OS. Audiva ne doit pas simuler une détection universelle de téléviseurs ni contourner les restrictions du système.

### Compatibilité cible

- Google Cast / Chromecast et récepteurs Cast compatibles.
- AirPlay sur les appareils Apple compatibles via les composants système natifs.
- Ordinateur récepteur : prise en charge des solutions Cast compatibles et, si nécessaire, d’une page récepteur Audiva ouverte par l’utilisateur sur le même réseau.
- DLNA/UPnP : évalué comme extension ultérieure, après validation des formats, de la découverte réseau locale et de la sécurité.

### Comportement attendu

- Bouton Cast visible dans le lecteur uniquement quand la plateforme permet la fonction.
- Liste réelle des récepteurs disponibles, état de connexion, appareil sélectionné et erreurs compréhensibles.
- Aucun appareil trouvé : instructions de vérification (même réseau, compatibilité et autorisation réseau local).
- La lecture locale reste disponible si aucun récepteur n’est détecté.
- Les fichiers locaux ne sont pas téléversés vers un serveur Audiva pour permettre le cast. Si un protocole exige une URL accessible par le récepteur, utiliser une solution locale approuvée par l’utilisateur et limitée au réseau local, sinon désactiver ce parcours et expliquer pourquoi.

## 7. Reconnaissance d’un morceau (« Identifier »)

Ajouter une action microphone accessible depuis la recherche et le lecteur :

1. L’utilisateur appuie sur **Identifier un morceau**.
2. Audiva explique l’usage du microphone et demande la permission au moment opportun.
3. Une écoute temporaire est analysée ; l’application affiche le titre, l’artiste, l’album et le résultat de correspondance lorsqu’ils sont fournis.
4. L’utilisateur peut rechercher le titre dans Audiva, l’ajouter à sa bibliothèque ou l’ouvrir dans les résultats disponibles.
5. En l’absence de correspondance, proposer de réessayer ou de saisir le titre manuellement.

### Choix technique et limites

ShazamKit est la piste prioritaire pour les applications natives Android et Apple : il permet de comparer une signature audio au catalogue Shazam et fournit des métadonnées de correspondance. L’intégration requiert le SDK et la configuration du service développeur appropriée. Il ne faut pas supposer qu’une API REST Shazam publique, sans clé ou utilisable directement depuis une PWA, existe.

Pour la PWA, afficher la fonction uniquement si une solution officiellement prise en charge et autorisée est disponible. Sinon, proposer un lien vers une application de reconnaissance installée ou une recherche manuelle ; ne pas scraper Shazam ni exposer de clé privée dans le navigateur.

### Confidentialité

- L’écoute démarre seulement après une action explicite et l’autorisation microphone.
- Aucun enregistrement audio brut n’est conservé ni envoyé à Supabase.
- Afficher un indicateur d’écoute actif et arrêter immédiatement la capture après le résultat, l’annulation ou la perte de focus.
- L’utilisateur peut supprimer l’historique des morceaux identifiés.

## 8. Données, synchronisation et fonctionnement hors ligne

### Stockage local

- Fichiers audio originaux et autorisations de dossiers.
- Index local des métadonnées et pochettes incorporées ou déjà disponibles.
- Cache des paroles déjà obtenues, playlists locales, préférences et file de lecture.
- Historique local selon le réglage de l’utilisateur.

### Synchronisation cloud facultative

Avec Supabase et selon les préférences existantes : profil, préférences, playlists cloud, favoris, historique/statistiques autorisés, relations d’amitié, messages et notifications. Les fichiers audio locaux et les captures microphone n’y sont jamais envoyés. Toute action hors ligne est mise en attente localement, avec résolution des conflits visible lorsque nécessaire.

## 9. Sécurité, vie privée et accessibilité

- Demander les permissions au moment où la fonction est utilisée, expliquer leur utilité et offrir une solution de repli.
- Ne jamais demander un accès global au stockage lorsque le sélecteur de fichiers/dossiers suffit.
- Ne pas garder le microphone actif en arrière-plan pour la reconnaissance musicale.
- Protéger les sessions et secrets dans les stockages sécurisés de la plateforme ; aucune clé privée Shazam ou service n’est embarquée dans le code Web public.
- Contraste WCAG 2.2 AA visé, tailles de zones tactiles d’au moins 44 × 44 pt, VoiceOver/TalkBack, navigation clavier externe et prise en charge de la réduction des animations.
- Respecter l’autorisation réseau local nécessaire au cast et informer clairement l’utilisateur.

## 10. Critères d’acceptation

1. Un utilisateur peut ouvrir Audiva, naviguer et écouter ses titres locaux en mode avion après leur indexation.
2. La fermeture puis la réouverture conserve bibliothèque, playlists, favoris, thème et paroles en cache.
3. Android permet de sélectionner un dossier accessible via le sélecteur système et de réindexer ses nouveaux titres après réouverture.
4. iOS permet de sélectionner des fichiers ou un dossier autorisé et demande une nouvelle autorisation si le bookmark n’est plus valide.
5. La PWA indique ses limites de sélection de dossier et ne prétend pas surveiller un dossier sans permission durable.
6. L’utilisateur peut lire un titre local sur un récepteur compatible et contrôler la lecture depuis Audiva ; aucune liste fictive d’appareils n’est affichée.
7. La reconnaissance démarre seulement après action et permission, retourne les métadonnées d’une correspondance ou un état sans résultat, et ne conserve pas l’audio capté.
8. Les thèmes Audiva et Apple couvrent toutes les pages et restent lisibles sur petits écrans.
9. Les parcours Web existants continuent de fonctionner et aucune fonction n’est supprimée pour ajouter la couche mobile.
10. Les tests couvrent Android récent et version minimale retenue, iPhone/iPad pris en charge, PWA iOS/Android, Chrome desktop, mode hors ligne, permissions refusées, dossiers volumineux et absence de récepteur.

## 11. Découpage de réalisation

### Phase 1 — Base mobile

Navigation responsive, thèmes, mini-lecteur, bibliothèque locale, authentification, offline, favoris et playlists ; conservation des parcours Web.

### Phase 2 — Dossiers et métadonnées

Sélecteurs natifs Android/iOS, autorisations persistantes, indexation en arrière-plan, déduplication et gestion de dossiers suivis.

### Phase 3 — Cast

Google Cast et AirPlay natifs selon la plateforme, contrôle de session, compatibilité des flux et expérience récepteur ordinateur.

### Phase 4 — Identification musicale

Prototype ShazamKit natif, parcours permissions/confidentialité, résultats liés à la recherche Audiva et mesure de fiabilité. La fonction PWA reste conditionnée à une API ou capacité Web officiellement supportée.

### Phase 5 — Stabilisation et publication

Tests appareils réels, accessibilité, consommation batterie/données, reprise offline, sécurité, notices de confidentialité et préparation aux stores.

## 12. Risques et décisions à valider avant développement

- Choisir l’enveloppe mobile (Capacitor ou clients natifs dédiés) et les versions Android/iOS minimales.
- Valider la publication App Store/Play Store, les identifiants d’app, la configuration ShazamKit et les conditions d’usage du catalogue.
- Valider les récepteurs visés pour le cast ; aucune solution unique ne découvre et ne diffuse vers toutes les TV et tous les ordinateurs.
- Tester l’accès durable aux dossiers sur appareils réels et documenter les restrictions propres aux fournisseurs de fichiers.
- Définir précisément les fonctionnalités Spotify permises aux comptes non Premium sans promettre le contrôle ou la lecture que le service ne fournit pas.

## Références techniques

- [Apple — ShazamKit](https://developer.apple.com/shazamkit/) et [documentation ShazamKit](https://developer.apple.com/documentation/shazamkit)
- [Android — Accéder aux fichiers avec le Storage Access Framework](https://developer.android.com/training/data-storage/shared/documents-files)
- [Apple — Accès aux répertoires via UIDocumentPicker](https://developer.apple.com/documentation/uikit/providing-access-to-directories)
- [Google Cast — Web Sender SDK et navigateurs pris en charge](https://developers.google.com/cast/docs/web_sender)
- [Google Cast — Vue d’ensemble des applications sender et receiver](https://developers.google.com/cast/docs/overview)
