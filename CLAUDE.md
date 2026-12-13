# EcoDiet : consignes de travail

Application web Flutter (paquet `eco_diet_v0`, Flutter 3.44.0) et Supabase. Présentation, déploiement et structure : [README.md](README.md). Bêta : [BETA.md](docs/BETA.md).

**Chantier en cours** (rangement de l'architecture, branche `chantier-architecture`) : plan, décisions et avancement dans [ROADMAP.md](docs/ROADMAP.md), à lire avant de déplacer ou de restructurer du code.

## Commandes

Flutter n'est pas dans le PATH : utiliser le chemin complet.

```bash
~/development/flutter/bin/dart format lib test   # met en forme ; à lancer avant chaque commit
~/development/flutter/bin/flutter analyze        # doit répondre « No issues found! »
~/development/flutter/bin/flutter test           # tout doit passer ; 5 tests ignorés sans le dossier BDD/
```

Les trois sont contrôlés avant chaque publication (`scripts/vercel_build.sh`, `.github/workflows/deploy.yml`) : un seul fichier mal mis en forme arrête tout. L'analyse est stricte sur les types (`analysis_options.yaml`) : corriger l'alerte, ne pas la masquer par un `// ignore`.

Lancer l'app en local sur la bêta (`.claude/launch.json`, compilation release d'environ une minute, sans rechargement à chaud : relancer après une modification) :

| Configuration | Adresse | Usage |
|---|---|---|
| `ecodiet-beta` | http://localhost:8099 | Session de l'utilisateur : le compte officiel « Ecodiet » y est connecté. **Lecture seule** : aucune note, aucun commentaire, aucune publication, aucune suppression, aucun changement de favoris ou de profil. Seule adresse acceptée par les liens des e-mails. |
| `ecodiet-beta-test` | http://127.0.0.1:8100 | Session séparée (autre adresse, donc autre stockage) pour le compte de test : c'est ici qu'on essaie les actions connectées. |

Les deux lisent l'adresse, la clé publique et le compte de test dans `.claude/beta.env`, non versionné ; ne jamais recopier le mot de passe dans une réponse. Elles passent `--dart-define=APP_LOG=true` : les journaux de `appLog` (dont les erreurs ignorées `_logIgnored`) s'affichent dans la console du navigateur, alors que le mode release les tait d'habitude. Le mode debug ne sert pas : il reste bloqué sur une page blanche dans le navigateur intégré. Après une relance, le service worker de Flutter peut encore servir l'ancienne version : vider le cache de l'onglet (`caches` et `navigator.serviceWorker`) puis recharger avant de vérifier quoi que ce soit.

## Règles

- **Git** : pas de commit ni d'envoi sans demande explicite. Travailler sur `beta` ; `main` est le site public.
- **Opérations distantes** (Supabase, Vercel, GitHub, Google) : seulement avec l'accord explicite de l'utilisateur.
- **Migrations** : ne jamais modifier une migration déjà appliquée, même un commentaire. Pour changer la base, ajouter une migration dans `supabase/migrations/`, appliquée d'abord à la bêta.
- **Clés** : jamais de clé secrète (`sb_secret_…`, `service_role`) dans le code, un fichier d'environnement ou Git. L'app n'utilise que la clé publique (`sb_publishable_…`).
- **Clés de stockage** `bridge_local_…`, `bridge_session_…` et `taste_profile_…` : ne pas les renommer, sinon les appareils perdent session, favoris et dossiers.
- **Comportement et design** : ne pas les changer sans accord. Pour fusionner deux versions d'une même règle, écrire d'abord un test qui fixe le résultat actuel.
- **Tests** : toute correction de défaut vient avec un test. Ne retirer un test que s'il protège du code supprimé, et le dire.

## Conventions de code

Elles valent pour tout code nouveau ou modifié. Le vocabulaire est appliqué partout ; la structure et les erreurs, pas encore : ne pas mettre le code existant en conformité au passage, mais dans un commit à part, avec accord.

### Vocabulaire : une idée, un mot

Noms de classes, fonctions, variables et fichiers en **anglais**. Restent en français : les textes affichés, les commentaires, les colonnes et fonctions Supabase (`titre`, `publier_recette`), les clés JSON et les clés de stockage. La traduction se fait à un seul endroit, à la lecture ou à l'envoi des données (`fromMap`, `fromRow`, `params`).

| Idée | Mot du code | À ne plus introduire |
|---|---|---|
| recette | `recipe` ; `RecipePreview` (vignette), `RecipeDetails` (fiche complète) | `recette` |
| dossier, favori | `folder`, `favorite` | |
| régime | `diet` | `regime` |
| allergène | `allergen` | `allergene` |
| auteur | `author` | `auteur` |
| étape | `step` | `etape`, `instruction` |
| durée | `duration` (`durationMinutes`), `timeBin` (tranche de durée) | `duree`, `dureeMinute`, `temps` |
| titre | `title` | `titre` |
| ustensile | `utensil` | `equipement`, `equipment` |
| type de plat | `dishType` | `typePlat` |
| objectif | `goal` | `objectif` |
| goûts | `taste` | |
| avis (note et commentaire) | `review` ; `rating`, `ratingCount` (note), `comment`, `commentCount` (commentaire) | `note` (au sens de `rating`), `commentaire` |
| libellé | `label` | `libelle` |
| date de publication | `createdAt` | `creeLe` |
| compte officiel | `official` | `officiel` |
| santé, carbone | `health`, `carbon` | `sante`, `carbone` |
| pertinence | `relevance` | `pertinence` |
| saison | `season` | `saison` |
| nom, prénom | `lastName`, `firstName` | `nom`, `prenom` |
| pseudo, portions, occasion | `pseudo`, `portions`, `occasion` | `username`, `servings` |
| photo | `photo` (fichier ou chemin), `imageUrl` (adresse prête à afficher) | |

Exceptions :

- les constantes de `Micronutrient` (`vitamineC`, `cuivre`…) sont aussi les clés lues dans `assets/data/` : ne pas les traduire ;
- `RecipeDisplayModel.category` est le type de plat, et `RecipeFilters.diets` mélange régimes et types de plat (`isDietLabel` les sépare) : noms anciens, à revoir avec le découpage des pages.

Idée absente du tableau : chercher d'abord le mot déjà employé dans `lib/`, puis l'ajouter ici.

### Structure d'une page

Un écran = un dossier, page comprise. Modèle à suivre : `lib/pages/folder/`.

- `lib/pages/<nom>/<nom>_page.dart` : assemble la page, écoute le contrôleur, gère navigation et messages. Pas d'appel à `EcoDietApi`.
- `lib/pages/<nom>/<nom>_controller.dart` : état et logique, dans un `ChangeNotifier` sans widget ni `BuildContext`. `EcoDietApi` est injectable (`EcoDietApi? api`) pour les tests.
- `lib/pages/<nom>/<nom>_widgets.dart` : affichage seul ; données et actions reçues en paramètres. Un gros bloc a son propre fichier.
- Widget utilisé par plusieurs pages : `lib/widgets/`. À la racine, les pièces communes (`App…`), qui ne connaissent ni données ni compte ; `recipe/` : carte de recette et badges ; `account/` : avatar, choix du compte, objectif, profil public, dossiers. Seuls deux parcours de `account/` appellent l'API : `goal_picker` et `public_profile_editor` ; ne pas en ajouter.
- Calcul ou règle métier, sans réseau : `lib/rules/`. Accès aux données : `lib/services/`.
- Viser moins de 400 lignes par fichier. Une petite page sans logique n'a pas besoin de contrôleur.
- Chaque contrôleur a son test : `test/pages/<nom>_controller_test.dart`.

### Style et pièces communes

Style « Doux », choisi le 12/12/2026 ; pages faites : profil, accueil, « Voir tout » et fiche recette.

- Réglages : `lib/utils/app_style.dart` (`AppTextStyles`, `AppRadius`, `AppSpacing`, `AppSizes`, `AppShadows`) et `lib/utils/app_colors.dart`.
- Pièces, dans `lib/widgets/` : `AppButton` (`primary`, `secondary`, `quiet`, `danger`, `onDark`), `AppIconButton`, `AppCard`, `AppListCard` et `AppListRow`, `SectionTitle`, `AppPill` (verte, `strong`, `neutral`, `orange`, `red`), `AppEmptyState`, `AppTextField`, `AppSearchField`, `AppMessageField` (texte à publier), `RemovableChip`, `CardCarousel`, `AppMenuButton` (menu « … »), `AppDialog`, `showAppSheet`, `showAppMessage`. Tests : `test/widgets/common_widgets_test.dart`.
- **Règle** : une page refaite ou nouvelle prend ces pièces et ces réglages, jamais de taille de texte, de couleur ni d'arrondi écrits à la main. Il manque une pièce : la créer dans `lib/widgets/`, avec son test.
- Une seule version d'une pièce pour téléphone et ordinateur ; elle s'adapte à la largeur reçue (`LayoutBuilder`).
- Les pages pas encore refaites gardent leur style : ne pas les convertir au passage, ni toucher au thème (`lib/app/app_theme.dart`), sans accord.

### Erreurs

- Toujours `catch (error, stack)`, jamais `catch (_)`, et garder une trace : `_logIgnored` dans `lib/services/api/`, `appLog.w(…, error: error, stackTrace: stack)` ailleurs. Aucune donnée personnelle ni clé dans le message.
- Service : lancer l'exception de son domaine (`SocialException`, `ReviewException`, `PublishException`, `AccountException`) avec un message français prêt à afficher. Un message technique ne va jamais à l'écran ; ceux de nos fonctions Supabase (`publier_recette`, `definir_profil`…) sont écrits pour être affichés.
- Page : dire à la personne ce qui a échoué. Une action refusée revient à l'état d'avant (`notSavedMessage`, dans `text_labels.dart`).
- Erreur sans conséquence (suggestions absentes, vieille photo non retirée) : continuer, avec une trace et un commentaire qui dit pourquoi.

## Relecture indépendante

Après les tests et avant de proposer le commit, faire relire le diff par un sous-agent neuf (outil Agent, `general-purpose`) quand le changement touche :

- la connexion, la session ou les données du compte (favoris, dossiers, préférences, goûts) ;
- les allergies et les régimes ;
- l'envoi, la publication ou la suppression de données, les migrations, les règles RLS ;
- un découpage de page ou de service, ou plus de 300 lignes de `lib/`.

Cette section vaut demande explicite de l'utilisateur. Pas de relecture pour les textes, la documentation, la mise en forme ou une petite correction isolée.

Consignes au relecteur : lecture seule (ni modification, ni commit, ni opération distante), le but du changement, la commande `git diff` à lire, et chercher surtout ce que les tests ne voient pas : actions simultanées, refus du serveur, changement de compte, comportement modifié sans accord. Vérifier chaque remarque dans le code avant de corriger, corriger avec un test, puis dire à l'utilisateur ce que la relecture a trouvé.

## Où est quoi

| Sujet | Référence |
|---|---|
| Accès aux données | `EcoDietApi()` (`lib/services/ecodiet_api.dart`), découpé par domaine dans `lib/services/api/` (fichiers `part`). Les tests le remplacent par `_FakeApi implements EcoDietApi` : retirer une méthode de l'API oblige à mettre à jour ces fausses API. |
| Allergies, régimes, filtres, tri | `lib/rules/recipe_filtering.dart` (`isRecipeAllowed`, `allergyKeywords`, `DietLevel`) |
| Goûts et recommandations | `lib/rules/taste_logic.dart`, `lib/rules/taste_recommendation.dart` ; cartes à swiper et enregistrement des votes : `lib/services/taste_session.dart` |
| Scores | `carbon_calculator`, `season_calendar`, `nutrition_calculator`, `micronutrients`, `goal_fit` dans `lib/rules/` ; données dans `assets/data/`, générées par `scripts/*_mapping.py` |
| Normalisation des ingrédients pour les scores | `lib/rules/ingredient_text.dart`, copie de `scripts/texte_ingredient.py` : modifier les deux côtés |
| Libellés affichés | `lib/utils/text_labels.dart` (« Végan » partout) |
| Couleurs, textes, arrondis, espaces | `lib/utils/app_colors.dart`, `lib/utils/app_style.dart` |
| Objectifs, régimes et allergies proposés (codes enregistrés dans les profils) | `lib/models/account_options.dart` ; leurs cartes et puces : `lib/widgets/account/account_choices.dart` |
| Modèle d'une carte de recette | `RecipeDisplayModel` (`lib/models/recipe_display.dart`) ; filtres et tri choisis : `lib/models/recipe_filters.dart` |
| Adresse des photos de recettes | `recipeImageUrl` (`lib/utils/recipe_image.dart`) |
| Adresses des pages, thème, onglets, navigation | `lib/app/` (`app_routes`, `app_theme`, `main_tabs_page`, `app_navigation`) ; onglet affiché : `lib/utils/current_tab.dart` |
| Favoris affichés | `FavoritesService` ; enregistrement par `EcoDietApi.toggleFavorite` (appareil et table `user_state`) |
| Préférences (régime, allergies), nom, objectif | table `utilisateurs` |
| Schéma de la base | `supabase/migrations/` (RLS partout) |

## Données

- Catalogue de la bêta : environ 300 recettes, publiques, lues par les vues `v_recette_preview` et `v_recette_complete`.
- Les inscriptions de la bêta sont fermées : les comptes sont créés à la main dans Supabase.

## Historique

- [CLEANUP.md](docs/archives/CLEANUP.md) : journal du nettoyage du 11/12/2026, chantiers C1 à C8.
- [MIGRATION_SUPABASE.md](docs/archives/MIGRATION_SUPABASE.md) : historique du passage à Supabase.
- Ce sont des archives : les règles utiles sont ici.
