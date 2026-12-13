# EcoDiet Web

Application web Flutter de recettes saines et durables : catalogue avec scores (impact carbone, saison, santé, adéquation à son objectif), swipe de goûts, favoris et dossiers, quiz nutritionnels, et, sur la bêta, recettes publiées par les membres, abonnements, notes et commentaires.

| | Site public | Bêta |
|---|---|---|
| Branche | `main` | `beta` |
| Adresse | https://ecodiet.github.io/ecodiet_web/ | https://ecodiet-beta.vercel.app/ |
| Hébergement | GitHub Pages ([deploy.yml](.github/workflows/deploy.yml)) | Vercel ([scripts/vercel_build.sh](scripts/vercel_build.sh)) |
| Projet Supabase | `pugsudoddjlmiyzjdcxq` | `acmiombeweljucnhbjts` |

Le [guide de la bêta](docs/BETA.md) décrit les deux environnements et la procédure de publication. Les dossiers `android/` et `ios/` restent disponibles pour une future application mobile.

---

## Données : Supabase uniquement

Toutes les données viennent de Supabase : catalogue (vues `v_recette_preview` et `v_recette_complete`), photos (bucket `recettes`), comptes, données des comptes (`utilisateurs`, `user_state`, `user_swipe`), quiz, et sur la bêta profils, avis et recettes des membres.

La base est décrite entièrement par les migrations de [supabase/migrations](supabase/migrations) : voir [supabase/README.md](supabase/README.md). Une migration déjà appliquée ne se modifie jamais : on en ajoute une nouvelle.

### Configuration

L'app a besoin de deux valeurs, passées à la compilation :

| Variable | Où | Valeur |
|---|---|---|
| `SUPABASE_URL` | `--dart-define` au lancement | `https://<projet>.supabase.co` |
| `SUPABASE_ANON_KEY` | `--dart-define` au lancement | la clé **publique** du projet (`sb_publishable_…`) |

Sans elles, l'app affiche « Configuration manquante ».

**Jamais de clé secrète** (`sb_secret_…`, `service_role`, `SUPABASE_SERVICE_KEY`) dans Flutter, dans un fichier `env`, chez l'hébergeur ou dans Git : elle donne tous les droits sur la base. Tout ce qui est passé par `--dart-define` finit dans le JavaScript du site : seule la clé publique y a sa place.

---

## Lancer en local

Installer Flutter (version 3.44, la même qu'en production), puis :

```bash
flutter pub get
```

```bash
flutter run -d chrome --dart-define=SUPABASE_URL=https://<projet>.supabase.co --dart-define=SUPABASE_ANON_KEY=<clé publique>
```

Pour se connecter avec un compte depuis `localhost`, l'adresse locale doit être autorisée dans le projet Supabase (Authentication > URL Configuration). Sur la bêta, `http://localhost:8099/**` l'est déjà :

```bash
flutter run -d chrome --web-port 8099 --dart-define=SUPABASE_URL=https://acmiombeweljucnhbjts.supabase.co --dart-define=SUPABASE_ANON_KEY=<clé publique de la bêta>
```

### Vérifier

```bash
dart format lib test
```

```bash
flutter analyze
```

```bash
flutter test
```

5 tests sont ignorés quand le dossier `BDD/` (données d'origine, non versionnées) est absent.

---

## Déploiement

- **Site public** : chaque envoi sur `main` lance [deploy.yml](.github/workflows/deploy.yml) : mise en forme, analyse, tests, vérification des secrets `SUPABASE_URL` et `SUPABASE_ANON_KEY` (il refuse une clé secrète), compilation, publication sur GitHub Pages.
- **Bêta** : chaque envoi sur `beta` contrôle la mise en forme, lance l'analyse et les tests, puis recompile le site Vercel (variables définies dans le projet Vercel). Si une étape échoue, la version précédente reste en ligne.
- Les nouvelles migrations s'appliquent d'abord à la bêta, puis au projet public quand le code qui s'en sert arrive sur `main` (voir [BETA.md](docs/BETA.md)).

---

## Structure du code

```
lib/
├── main.dart              # Démarrage, configuration Supabase, écran d'erreur
├── app/                   # Adresses des pages, thème, écran à onglets, barre de navigation
├── pages/                 # Un écran = un dossier, page comprise
├── widgets/               # Composants partagés (boutons, cartes, champs, images)
│   ├── recipe/            # Carte de recette et badges de scores
│   └── account/           # Avatar, choix du compte, objectif, profil public, dossiers
├── rules/                 # Calculs et règles, sans réseau
│   ├── recipe_filtering.dart, taste_logic.dart, taste_recommendation.dart
│   │                      # Filtres, allergies, régimes, tri, recommandations
│   └── carbon_calculator.dart, nutrition_calculator.dart, season_calendar.dart, goal_fit.dart
│                          # Scores carbone, santé, saison, adéquation à l'objectif
├── services/
│   ├── ecodiet_api.dart   # Point d'entrée unique EcoDietApi() : configuration et état partagé
│   ├── api/               # Ses domaines : session et profil, catalogue, favoris et dossiers, goûts, quiz
│   ├── supabase_*.dart    # Accès au catalogue (REST) et aux comptes (client Supabase)
│   └── favorites_service.dart, review_service.dart, social_service.dart, recipe_publisher.dart, taste_session.dart
├── models/                # Recette, utilisateur, quiz, profil de goûts, options du compte, modèles d'affichage
└── utils/                 # Couleurs (app_colors), textes affichés, dates, journal, mise en page, adresses des photos, onglet affiché
```

Règles de rangement :

- un écran garde son état et sa mise en page ; les calculs et règles sans réseau vont dans `rules/`, l'accès aux données dans `services/`, et sont testés dans `test/` ;
- les couleurs viennent de `AppColors` (`lib/utils/app_colors.dart`) ;
- tout accès aux données passe par `EcoDietApi()`. Les tests remplacent l'API par une fausse (`_FakeApi implements EcoDietApi`).

Autres dossiers :

| Dossier | Contenu |
|---|---|
| [docs/](docs/) | Guide de la bêta et [accessibilité](docs/ACCESSIBILITE.md) |
| [docs/archives/](docs/archives/) | [Journal du nettoyage](docs/archives/CLEANUP.md) et [migration vers Supabase](docs/archives/MIGRATION_SUPABASE.md) |
| `assets/logo/` | Logos affichés dans l'app |
| `assets/data/` | Saison, impact carbone et valeurs nutritionnelles des ingrédients, générés par `scripts/*_mapping.py` |
| `test/` | Tests, rangés comme `lib/` (`app/`, `pages/`, `rules/`, `services/`, `widgets/`) ; aides communes dans `helpers/`. À la racine, ceux qui contrôlent tout le projet |
| `supabase/` | Migrations, quiz de démonstration, données de test locales |
| `scripts/` | Génération des données d'ingrédients, compilation Vercel |

---

## Accessibilité

L'app vise le niveau WCAG 2.1 AA : navigation au clavier, libellés pour les lecteurs d'écran, contrastes, tailles des cibles. Détail dans [ACCESSIBILITE.md](docs/ACCESSIBILITE.md).
