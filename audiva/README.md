# audiva

## Configuration Supabase mobile

Le démarrage mobile lit `assets/config/supabase.json`, qui ne contient que l’URL Supabase et sa clé publique `anon`/publishable. Après modification du `.env` web, synchronisez ces deux valeurs puis arrêtez et relancez complètement l’application :

```sh
python3 tool/sync_supabase_config.py
flutter run
```

En alternative, les valeurs peuvent être fournies au build :

```sh
flutter run --dart-define-from-file=.env.mobile.json
```

Les écrans sociaux réutilisent les tables et RPC Audiva déjà protégés par RLS. Seule une clé publique client est attendue. Les comptes existants peuvent se connecter; une nouvelle inscription peut demander la confirmation e-mail configurée dans Supabase.

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
