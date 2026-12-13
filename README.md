# EcoDiet Web

Application web Flutter de recettes saines et durables : catalogue avec scores (impact carbone, saison, santé, adéquation à son objectif), swipe de goûts, favoris et dossiers, quiz nutritionnels, recettes publiées par les membres, abonnements, notes et commentaires. Les nouveautés passent d'abord par la bêta.

| | Site public | Bêta |
|---|---|---|
| Branche | `main` | `beta` |
| Adresse | https://ecodiet.github.io/ecodiet_web/ | https://ecodiet-beta.vercel.app/ |
| Hébergement | GitHub Pages ([deploy.yml](.github/workflows/deploy.yml)) | Vercel ([scripts/vercel_build.sh](scripts/vercel_build.sh)) |
| Projet Supabase | `pugsudoddjlmiyzjdcxq` | `acmiombeweljucnhbjts` |

### Par où commencer

| Je veux… | Document |
|---|---|
| Retrouver un écran, ranger du code, choisir un nom | [ARCHITECTURE.md](docs/ARCHITECTURE.md) |
| Connaître les défauts, ce qui reste à vérifier et les fonctions à venir | [ROADMAP.md](docs/ROADMAP.md) |
| Publier, ajouter un testeur, modérer, régler Supabase ou Vercel | [BETA.md](docs/BETA.md) |
| Changer la base de données | [supabase/README.md](supabase/README.md) |
| Vérifier l'accessibilité | [ACCESSIBILITE.md](docs/ACCESSIBILITE.md) |
| Connaître les règles de travail (aussi lues par Claude) | [CLAUDE.md](CLAUDE.md) |

---

## Données : Supabase uniquement

Toutes les données viennent de Supabase : catalogue (vues `v_recette_preview` et `v_recette_complete`), photos (bucket `recettes`), comptes, données des comptes (`utilisateurs`, `user_state`, `user_swipe`), quiz, profils, avis et recettes des membres.

La base est décrite entièrement par des migrations : voir [supabase/README.md](supabase/README.md).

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
├── main.dart     démarrage
├── app/          adresses des pages, thème, onglets, barre de navigation
├── pages/        un écran = un dossier
├── widgets/      pièces communes (boutons, cartes, champs) ; recipe/, account/
├── services/     accès aux données : EcoDietApi() et Supabase
├── rules/        calculs et règles, sans réseau : allergies, filtres, goûts, scores
├── models/       descriptions des données
└── utils/        couleurs, styles, textes affichés, journal
```

Le détail (chaque écran et ses tests, qui peut utiliser qui, où ranger un nouveau fichier) est dans [ARCHITECTURE.md](docs/ARCHITECTURE.md).

| Autre dossier | Contenu |
|---|---|
| `assets/` | Logos, polices, et données des ingrédients (saison, carbone, nutrition) générées par `scripts/*_mapping.py` |
| `test/` | Tests, rangés comme `lib/` ; à la racine, ceux qui contrôlent tout le projet |
| `supabase/` | Migrations, quiz de démonstration, données de test locales |
| `scripts/` | Génération des données d'ingrédients, compilation Vercel |
| `web/` | Page d'accueil du site et icônes |
| `android/`, `ios/` | Gardés pour une future application mobile |
| `docs/archives/` | Historique : [nettoyage](docs/archives/CLEANUP.md), [passage à Supabase](docs/archives/MIGRATION_SUPABASE.md) et [chantier d'architecture](docs/archives/CHANTIER_ARCHITECTURE.md) |
