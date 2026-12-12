# Nettoyage du code EcoDiet

> Archive du 11 décembre 2026. Le 12 décembre, les dossiers `windows/`, `linux/` et `macos/` ont été retirés de la branche `beta`. Les dossiers `android/` et `ios/` sont conservés. Le [README](../../README.md) décrit l’organisation actuelle.

Suivi du nettoyage du code, à partir de l'audit du 11/12/2026. L'audit a été fait en lecture seule : aucun code n'a été modifié.
Ce fichier et le code suffisent pour reprendre le travail. Aucune conversation précédente n'est nécessaire.

## 0. Comment travailler à chaque session

1. Lire ce fichier en entier. Lire ensuite seulement les fichiers du chantier choisi (§7).
2. Prendre le premier chantier qui n'est pas terminé, sauf si l'utilisateur en demande un autre.
   - Un chantier tient en une session.
   - S'il déborde, noter dans le journal (§8) où l'on s'est arrêté.
3. Règles :
   - Ne changer ni le design ni le comportement, sauf une décision validée au §6.
   - Ne perdre aucune vérification des tests. On peut déplacer ou réécrire un test.
   - Pour fusionner deux versions d'une même règle, écrire d'abord un test qui fixe le résultat actuel.
   - Aucune opération distante (push, Supabase, Google Cloud, Vercel) sans l'accord explicite de l'utilisateur.
   - Ne jamais modifier une migration Supabase déjà appliquée, même un commentaire. Pour changer la base, créer une nouvelle migration.
   - Ne jamais placer de clé secrète (`SUPABASE_SERVICE_KEY`, `sb_secret_…`) dans le code, les fichiers d'environnement ou Git.
4. Vérifier avant de terminer. Flutter n'est pas dans le PATH :
   - `~/development/flutter/bin/flutter analyze` doit répondre « No issues found! » ;
   - `~/development/flutter/bin/flutter test` : tout doit passer. Le nombre de tests attendu est celui de la dernière ligne du journal (§8). Si des tests sont retirés, dire lesquels et pourquoi dans le journal.
5. Terminer :
   - cocher les tâches faites ;
   - corriger les sections 1 à 4 si elles ne sont plus exactes ;
   - ajouter une ligne au journal (§8) ;
   - **ne pas faire de commit** : l'utilisateur garde les changements dans le dossier local. Ne pas toucher à l'index Git non plus (`rm` plutôt que `git rm`).

Les emplacements sont donnés par fichier et par nom de fonction, jamais par numéro de ligne, car les lignes bougent. On les retrouve avec `grep -n`.

---

## 1. Architecture actuelle

**Application.** Flutter web : paquet `eco_diet_v0`, Flutter 3.44.0. Le code est dans `lib/` (73 fichiers, environ 25 000 lignes) et les tests dans `test/` (36 fichiers).

**Données.** Supabase fournit la connexion, les tables, les vues, les fonctions RPC et le stockage des photos (bucket `recettes`). Le schéma ne change que par `supabase/migrations/` (16 migrations). La sécurité ligne par ligne (RLS) est active sur toutes les tables.
L'ancien « pont », un service Google Cloud Run qui servait les données BigQuery, n'est plus utilisé par l'app : la connexion qui passait par lui a été retirée en C3, les données en C4. Le service lui-même tourne peut-être encore chez Google (voir D1).

**Hébergement.**

| Site | Branche | Construit par | Projet Supabase |
|---|---|---|---|
| Public (GitHub Pages) | `main` | `.github/workflows/deploy.yml` | `pugsudoddjlmiyzjdcxq` (Irlande) |
| Bêta (Vercel, projet `ecodiet_app`) | `beta` | `scripts/vercel_build.sh` | `acmiombeweljucnhbjts` (Paris) |

**Configuration.** Deux fichiers sont embarqués dans le site :
- `assets/env.development`, utilisé quand on lance l'app en local ;
- `assets/env.production`.

Les options `--dart-define` passées au build remplacent leurs valeurs. Depuis C4, ces fichiers ne contiennent plus que `DATA_PROVIDER=supabase`. L'adresse et la clé publique de Supabase sont passées au build (`deploy.yml`, `vercel_build.sh`, ou `--dart-define` en local). Sans elles, l'app affiche « Configuration manquante » au démarrage.

**Organisation de `lib/`.**

| Emplacement | Rôle |
|---|---|
| `main.dart` | Démarrage, lecture de la configuration, chargement des calculateurs, routes, écran à onglets `MyHomePage`. |
| `services/ecodiet_api.dart` | **Point d'entrée de tous les écrans vers les données** (singleton `EcoDietApi()`, 1 492 lignes) : session, catalogue, favoris, dossiers, préférences, goûts, quiz. Crée les services Supabase ci-dessous et les expose (`social`, `reviews`, `recipePublisher`). |
| `services/supabase_catalog.dart` | Lecture du catalogue et des quiz par des requêtes HTTP écrites à la main. |
| `services/supabase_account.dart` | Comptes, profil, état du compte, swipes et scores de quiz, avec le client Supabase officiel. |
| `services/social_service.dart` | Profils publics et abonnements. |
| `services/review_service.dart` | Notes, commentaires et signalements. |
| `services/recipe_publisher.dart` | Publication d'une recette et contrôle des photos. |
| `services/` (calculs) | `carbon_calculator`, `season_calendar`, `nutrition_calculator`, `micronutrients`, `goal_fit`, `ingredient_text`, `recipe_draft`. |
| `services/favorites_service.dart` | Liste des favoris en mémoire (singleton). |
| `models/` | `recette.dart` (recettes lues dans la base), `user.dart` (utilisateur, dossiers, quiz, préférences), `taste_profile.dart` (votes de l'écran « Goûts »). |
| `pages/*_page.dart` | Un fichier par écran, avec un sous-dossier du même nom pour ses morceaux. |
| `pages/home/` | Accueil : `home_controller`, `filter_panel`, cartes. Contient aussi deux fichiers utilisés partout : **`home_models.dart`** (`RecipeDisplayModel`, le modèle d'affichage d'une recette, cité 74 fois) et **`recipe_filtering.dart`** (filtres, règles de régime et d'allergies). |
| `pages/taste/` | Écran « Goûts » (swipes). **`taste_logic.dart`** (allergies, régime, noms d'ingrédients) et `taste_recommendation.dart` servent aussi à l'accueil. |
| `pages/recipe_infos/` | Fiche recette. **`recipe_text.dart`** (`fixMojibake`, `formatDuration`…) sert aussi à un service. |
| `widgets/` | Composants partagés : `app_navigation` (barres, onglet courant `currentTab`), `cover_network_image`, badges, avatar, `choice_widgets`. |
| `utils/` | `text_labels` (libellés affichés), `responsive`. |

**Gestion de l'état.** Quatre mécanismes coexistent :
- des singletons : `EcoDietApi()`, `FavoritesService()` ;
- des `ValueNotifier` globaux : `currentTab`, `currentGoal`, `SocialService.changes`, `ReviewService.changes` ;
- des contrôleurs : `HomeController`, `ProfileController`, `FolderController` ;
- des écrans qui appellent l'API eux-mêmes et se redessinent avec `setState`.

**Données d'un compte.**
- La table `utilisateurs` contient l'identité, l'objectif, le régime, les allergies et les mesures saisies à l'inscription.
- La table `user_state` contient un document JSON par utilisateur : favoris, dossiers, préférences et nom. Ce document est recopié sur l'appareil, dans `flutter_secure_storage`, sous les clés `bridge_local_<utilisateur>_<suffixe>`.
- Les votes « Goûts » sont dans la table `user_swipe`.
- Les scores de quiz sont enregistrés (`saveQuizScore`), mais aucune fonction ne les relit.

**Autour de l'app.**
- `supabase/` : migrations (la référence du schéma), `seed.sql`, `quiz/demo.sql`, `config.jsonc`, `README.md`.
- `scripts/` :
  - `carbone_mapping.py`, `saison_mapping.py` et `nutrition_mapping.py`, avec leurs sources JSON, génèrent `assets/data/*.json` à partir d'Agribalyse, de l'ADEME et de Ciqual ;
  - `texte_ingredient.py` est le jumeau Python de `services/ingredient_text.dart` ;
  - `vercel_build.sh` construit la bêta ;
  - les autres scripts (BigQuery, Windows) sont obsolètes.
- Obsolètes : `server/auth/` (jamais déployé), `database/` (anciens schémas et exports), `firebase.json`, `netlify.toml`, `web/_redirects`.
- Documentation :
  - `README.md` est périmé ;
  - `MIGRATION_SUPABASE.md` est l'historique de la migration ; sa « phase 7 » correspond à ce nettoyage ;
  - `BETA.md`, `ACCESSIBILITE.md`, `supabase/README.md`.

---

## 2. Règles métier et version de référence

Chaque règle doit n'exister qu'en une version, la « référence », que tout le reste réutilise.

| Règle | Référence à garder | Autres versions à faire converger | Chantier |
|---|---|---|---|
| Impact carbone | `services/carbon_calculator.dart` (données : `scripts/carbone_mapping.py`) | aucune | à garder |
| Saison | `services/season_calendar.dart` (données : `scripts/saison_mapping.py`) | aucune | à garder |
| Nutrition, Nutri-Score, micronutriments | `services/nutrition_calculator.dart`, `services/micronutrients.dart` | aucune | à garder |
| Adéquation à l'objectif | `services/goal_fit.dart` (`UserGoal`, `currentGoal`) | aucune : `goalOptions` reprend codes et libellés de `UserGoal` (C5) | fait |
| **Allergies** | `recipe_filtering` : `allergyKeywords`, `constraintsFromPreferences`, `isRecipeAllowed` (déplacés de `taste_logic` en C5, qui les réexporte). Comprend les codes de l'inscription, les libellés français (« Fruits à coque »…) et les « faux amis ». | aucune : les recommandations (`buildRecommendedRecipes`), le filtre « Exclure un allergène » (D2), le swipe et l'inscription l'utilisent | fait |
| **Régime** | `recipe_filtering` : `DietLevel`, `dietLevelFromLabel`, `recipeDietLevel`, `requiredDietLevel` (plusieurs libellés) | aucune (`_requiredLevelForFilter` et `violatesRegime` retirés en C5) | fait |
| Libellés affichés (types de plat, régimes, allergènes) | `utils/text_labels.dart` (`typeDisplayLabel`, `dietDisplayLabel`, `allergenDisplayLabel`, `tagDisplayLabel`, `capitalizeFirst`) | aucune. Vegan s'affiche partout « Végan » (D2). Seuls les libellés du profil de goûts « Poisson » et « Viande » restent propres à `taste_logic`, volontairement. | fait |
| Nom d'ingrédient (normalisation) | `services/ingredient_text.dart` (`normalizeIngredient`, `mainClause`, `removeAccents`). Un test vérifie qu'elle donne les mêmes résultats que `scripts/texte_ingredient.py`. | `taste_logic` (`ingredientDisplayName`, `ingredientKey`, `ingredientLine`), `recipe_filtering.ingredientFilterLabel` (avec son propre dictionnaire), `recipe_draft.productName`. Ils partagent maintenant la table d'accents, mais pas leur découpage (voir C5). | en partie |
| Retrait des accents | `ingredient_text.removeAccents` (table `_accents`) | aucune : `normalizeAscii` et `recipe_draft._fold` l'utilisent (C5) | fait |
| Réparation du texte mal encodé | `services/recipe_text.dart` (`fixMojibake`), déplacé en C7 | `normalizeAscii` répare aussi une partie de ces erreurs | C5, C7 |
| Pseudo disponible | `supabase_account.isPseudoAvailable`. En cas de réponse incertaine, il laisse continuer : la base refuse de toute façon un pseudo en double. | aucune : `social_service.isPseudoAvailable` suit la même règle depuis C5 | fait |
| Format du pseudo, longueur de la bio | `social_service` (`pseudoFormatError`, `maxBioLength`) | aucune | à garder |
| E-mail valide | le paquet `email_validator` | aucune (la fenêtre « Mot de passe oublié » l'utilise depuis C5) | fait |
| Mot de passe | 8 caractères minimum, espaces de début et de fin retirés (inscription, connexion, nouveau mot de passe) | Supabase accepte encore 6 caractères (`supabase/config.jsonc` et tableau de bord) : réglage distant, à faire avec l'accord de l'utilisateur | en partie |
| Contrôle des photos | `services/recipe_publisher.dart` : vérification du contenu réel du fichier, 5 Mo maximum, nom aléatoire. Réutilisé par `social_service`. | aucune | à garder |
| Ajout ou retrait d'un favori | `EcoDietApi.toggleFavorite` | `HomeController.toggleFavorite`, `feed_page._toggleFavorite`, `recipe_infos_page._toggleFavorite`, `FolderController` | C6 |
| Recommandation par les goûts | `services/taste_recommendation.dart` (déplacé en C7) | aucune. Un commentaire cite une vue SQL qui n'existe que dans `database/`. | C7 |
| Date relative, durée affichée | `review_service.relativeDate` (une fonction d'affichage rangée dans un service), `recipe_text.formatDuration` | aucune | C7 |

---

## 3. Relations importantes entre les modules

```
écrans (pages/) ─▶ EcoDietApi() ─┬─▶ SupabaseCatalog (HTTP à la main) ─────────▶ Supabase
      │                          ├─▶ SupabaseAccount (client officiel) ─────────▶ Supabase
      │                          └─▶ social / reviews / recipePublisher ────────▶ Supabase
      ├─▶ FavoritesService()   (favoris en mémoire, en plus de l'API)
      └─▶ calculateurs (carbone, saison, nutrition, objectif) ◀── assets/data/*.json
                                                                   (chargés dans main.dart)
```

- **Tout passe par `EcoDietApi()`.** Retirer une méthode de l'API peut casser les fausses API des tests : `test/home_controller_test.dart` et `test/folder_controller_test.dart` définissent `_FakeApi implements EcoDietApi`.
- **(Avant C7) `pages/home/` et `pages/taste/` s'importaient l'un l'autre** ; depuis C7, les règles sont dans `services/` et `models/`.
  - `taste/` importe `home_models` et `recipe_filtering` (8 imports).
  - `home_controller` importe `taste_logic` (`isRecipeAllowed`).
  - Ce sont des règles métier rangées dans des dossiers d'écrans.
- **(Avant C7) Un service dépendait d'un écran** ; depuis C7, aucun fichier de `services/`, `models/` ou `utils/` n'importe `pages/`. `services/ingredient_text.dart` importe `fixMojibake` depuis `pages/recipe_infos/recipe_text.dart`. C'est la seule dépendance de `services/`, `models/`, `widgets/` ou `utils/` vers `pages/`.
- **`pages/profile/` réutilise `pages/create_account/`** (options et widgets de l'inscription, 5 imports). C'est voulu.
- **Favoris (depuis C6)** : les écrans lisent `FavoritesService` (rempli par l'accueil) et passent tous par un seul geste, `FavoritesService.setFavorite`, qui appelle `EcoDietApi.toggleFavorite`. L'API les garde sur l'appareil (`_localFavoriteIds`) et dans `user_state`.
- **Régime, allergies et nom (depuis C6)** : une seule source, la table `utilisateurs`. L'appareil garde une copie des préférences pour le mode hors connexion. Les anciennes copies de `user_state` sont reprises une fois à la connexion (`_migrateLegacyState`). Les préférences circulent encore sous forme de `UserPreference(label, value)`.
- **Un seul cache du catalogue (depuis C6)** : 5 minutes dans `EcoDietApi` (`invalidateCatalogCache`). L'accueil ne garde que les quiz et les préférences (`_HomeDataCache`, 3 minutes).
- **Session (depuis C6)** : celle de Supabase fait foi ; plus de déconnexion après 2 heures (D5).
- **Les mises à jour entre écrans** passent par des notifications globales :
  - `SocialService.changes` est écouté par le fil, la page d'un membre et la carte de profil public ;
  - `ReviewService.changes` est écouté par l'accueil et le fil ;
  - `currentGoal` est écouté par les cartes, le panneau de filtres, la fiche recette et le choix d'objectif.

---

## 4. Problèmes confirmés

« Confirmé par test » signifie qu'un test ponctuel, lancé sur une copie isolée du projet, a reproduit le défaut.

### A. Fiabilité et sécurité

| ID | Problème | Fichiers | Chantier |
|---|---|---|---|
| P1 | ✅ Résolu en C4. L'app refuse de démarrer sans `GCP_BRIDGE_URL`, même en mode Supabase. Les deux fichiers `assets/env.*` contiennent l'adresse réelle du pont, publiée avec le site. | `lib/main.dart` (`_initialize`, `_environmentValue`), `assets/env.development`, `assets/env.production` | C4 |
| P2 | ✅ Résolu en C4 : sans réponse de Supabase, l'accueil affiche « Les recettes n'ont pas pu être chargées. Réessaie dans quelques instants. » et aucune autre source n'est consultée. Avant : si Supabase ne répond pas (par exemple quand le projet gratuit est en pause), l'app va chercher les données chez Google **sans rien dire**. Elle affiche alors un ancien catalogue, sans recettes de membres, avec des messages qui parlent de « Cloud Run ». Chemins concernés : `getAllRecettesPreview` → `getRecettesPreview` → `_bridgeGetRecettesFromRoot` ; `getRecetteComplete` → `getRecetteById` puis tables BigQuery ; `getAllIngredients` ; envoi et lecture des swipes. `SupabaseCatalog` renvoie `null` pour toute réponse autre que 200, ce qui déclenche ces replis. | `services/ecodiet_api.dart`, `services/supabase_catalog.dart`, `pages/home/home_controller.dart` | C4 |
| P3 | ✅ Résolu en C3. L'ancienne connexion, non sécurisée, est encore là. Elle télécharge toute la table des comptes (`dim_utilisateur`) dans le navigateur et compare des empreintes de mot de passe (`_matchesStoredPasswordHash`, `_hashPassword`, `_hashPasswordMd5`, `_hashPasswordSha1`). Elle reste **active en lancement local**, car `assets/env.development` contient `DATA_PROVIDER=gcp_bridge`. Le client server/auth est lui aussi encore présent : `_authCall`, `usesAuthService`, `sessionToken`, `isSessionTokenValid`. | `services/ecodiet_api.dart` (`login`, `register`, `requestPasswordReset`, `confirmPasswordReset`), `models/user.dart` (`passwordHash`), `assets/env.development` | C3 |
| P4 | ✅ Résolu en C5 (filtres retirés de `fallbackDiets`). **Confirmé par test, mais pas visible en pratique** (constaté pendant C1). Choisis, les filtres « Sans gluten » et « Sans lactose » donnent toujours 0 recette : le texte est cherché dans le type de plat et le régime, où il n'apparaît jamais. Mais ils ne sont proposés que si aucune recette n'est chargée : `HomeController.dietOptions` n'utilise `fallbackDiets` que si la liste tirée des recettes est vide. C'est donc du code presque mort. | `pages/home/recipe_filtering.dart` (`fallbackDiets`, `matchesDiet`), `pages/home/home_controller.dart` (`dietOptions`) | C5 |
| P5 | ✅ Résolu en C5 (D2 : le filtre utilise la règle des recommandations). **Confirmé par test.** « Exclure un allergène : Gluten » garde un cake à la farine, parce que le filtre ne lit que les étiquettes d'allergènes, qui sont incomplètes. Les recommandations, elles, l'excluent. Enjeu de **santé**. | `recipe_filtering.matchesFilters` comparé à `taste_logic.isRecipeAllowed` | C5 (décision D2) |
| P6 | En partie résolu en C5 : les espaces sont retirés partout. Reste le minimum de 8 dans Supabase (réglage distant). Le mot de passe n'est pas traité pareil partout. Un mot de passe choisi via « mot de passe oublié » qui finit par un espace ne permet plus de se connecter. Le minimum de 8 caractères n'est vérifié que par l'app. | `EcoDietApi.register`, `EcoDietApi.login`, `pages/login/reset_password_page.dart`, `supabase/config.jsonc` | C5 |
| P7 | ✅ Résolu en C6 : préférences et nom renvoient « non enregistré » si Supabase refuse ; les favoris renvoient la réponse réelle du serveur ; le quiz affiche une erreur de chargement ; une question sans bonne réponse est écartée. Des erreurs sont passées sous silence. `saveUserPreferences` et `updateProfile` répondent « enregistré » même si Supabase a refusé, car `_updateSupabaseProfile` avale l'erreur. `addToFavorites` et `removeFromFavorites` répondent `true` sans savoir si l'envoi à `user_state` a réussi (le chemin du pont, qui répondait `true` même en échec, est retiré en C4). Le quiz s'affiche vide, sans message, si le chargement échoue. Une question sans bonne réponse désigne en silence la première option (`correctAnswerIndex ?? 0`). Les silences commentés et voulus sont corrects et doivent rester : suggestions, aperçu du pseudo, `_removeQuietly`, `catchError` des étapes dans `swipe_recipe_details`. | `services/ecodiet_api.dart`, `pages/quiz_page.dart` | C6 |
| P8 | Les tests automatiques ne tournent que lors d'un envoi sur `main`, jamais sur `beta` ni sur une demande de fusion. 5 tests sont toujours ignorés, faute du dossier `BDD/`, qui n'est pas versionné. Parmi eux, la vérification que le Dart et le Python calculent la même chose. | `.github/workflows/deploy.yml`, `test/ingredient_rules_parity_test.dart`, `test/taste_dataset_test.dart`, `test/diet_dataset_test.dart` | C8 |

### B. Restes de Google Cloud, BigQuery et server/auth

| ID | Problème | Fichiers | Chantier |
|---|---|---|---|
| P9 | ✅ Résolu en C3 (server/auth) et C4 (pont). Le code du pont occupait une grande partie des 2 238 lignes du fichier central : `configureDataBridge`, `_useGcpBridge`, toutes les fonctions `_bridge*` et leurs caches, `kGcpImageBaseUrl`. La configuration lit encore `GCP_BRIDGE_URL` et `GCP_BRIDGE_API_KEY`. Des messages affichés parlent de « data bridge » et de « Cloud Run ». | `services/ecodiet_api.dart`, `main.dart`, `pages/home/home_controller.dart`, `.env.example`, `assets/env.*` | C3, C4 |
| P10 | ✅ Résolu en C2 (D3). Des fichiers hors de l'app sont obsolètes : `server/auth/` (environ 1 900 lignes, dépend de `@google-cloud/bigquery`), `database/` (environ 1,5 Mo ; `supabase_missing_tables.sql` y est même signalé comme incohérent), 4 scripts BigQuery ou Windows, `firebase.json`, `netlify.toml`, `web/_redirects`. | voir le chantier C2 | C2 |
| P11 | ✅ Résolu en C3. Un seul fichier de test vérifie à la fois le client server/auth et les écrans de mot de passe. | `test/auth_service_client_test.dart` | C3 |

### C. Règles métier en plusieurs versions (détails au §2)

| ID | Problème | Chantier |
|---|---|---|
| P12 | ✅ Résolu en C5 : une seule règle ; `buildRecommendedRecipes` ne renvoie plus jamais une recette contraire au profil. Trois règles d'allergies donnent des résultats différents. Le filtrage final est quand même sûr à l'accueil, parce que `HomeController` applique `isRecipeAllowed` après `buildRecommendedRecipes`. Mais `buildRecommendedRecipes`, utilisée seule, renvoie toute la liste quand aucune recette ne convient : elle laisse donc passer les allergènes. | C5 |
| P13 | ✅ Résolu en C5. Il y a quatre façons de lire un régime, et deux noms affichés pour vegan. | C5 |
| P14 | En partie résolu en C5 : une seule table d'accents, et `recipe_draft.ingredientLine` renommée `composeIngredientLine`. Les analyseurs gardent leur découpage (voir C5). Il y a cinq analyseurs de noms d'ingrédients et trois tables de retrait des accents. Deux fonctions différentes s'appellent `ingredientLine` : `taste_logic.ingredientLine(brut)` et `recipe_draft.ingredientLine(quantité, unité, nom)`. | C5 |
| P15 | ✅ Résolu en C5. Les codes d'objectif sont écrits deux fois, la disponibilité du pseudo a deux versions opposées, et l'e-mail est vérifié de deux façons. | C5 |

### D. Données et état

| ID | Problème | Fichiers | Chantier |
|---|---|---|---|
| P16 | ✅ Résolu en C6. Les favoris sont gérés à quatre endroits (voir §3), avec quatre copies du geste « ajouter ou retirer ». | `services/favorites_service.dart`, `pages/home/home_models.dart`, `pages/home/home_controller.dart`, `pages/feed_page.dart`, `pages/recipe_infos_page.dart`, `pages/folder/folder_controller.dart`, `services/ecodiet_api.dart` | C6 |
| P17 | En grande partie résolu en C6 : une seule source (`utilisateurs`), avec reprise unique des copies de `user_state`. Reste : l'objet typé à la place de `UserPreference(label, value)`. Les préférences et l'identité sont écrites deux fois (`user_state` et `utilisateurs`), avec la règle « l'appareil l'emporte sur le serveur ». `UserPreference(label, value)` est relu par recherche de texte dans le libellé. | `services/ecodiet_api.dart` (`saveUserPreferences`, `_applyLocalIdentity`, `_pushServerState`), `models/user.dart`, `pages/profile/profile_controller.dart` | C6 |
| P18 | ✅ Résolu en C6. Deux caches du catalogue, avec des durées différentes. | `EcoDietApi` (`_catalogCache`, `_cacheTtl`), `HomeController` (`_HomeDataCache`) | C6 |
| P19 | ✅ Résolu en C6 (D5 : plus de déconnexion après 2 heures). La session est gérée deux fois : par Supabase, et par une session maison qui déconnecte après 2 heures sans activité (`_sessionInactivityLimit`). | `services/ecodiet_api.dart` | C6 (décision D5) |
| P20 | En partie résolu en C6 : la ligne `utilisateurs` n'est plus lue qu'une fois à l'accueil. **Laissés volontairement** : la relecture des statistiques d'avis (la fiche est gardée 5 minutes en cache, la moyenne y serait périmée après une note) et `myProfile()` (une lecture par écran, et le nombre d'abonnés doit rester à jour). Des requêtes sont faites en double. La ligne `utilisateurs` est lue deux fois à chaque chargement de l'accueil (`getUserPreferences` puis `loadGoal`). Les statistiques d'avis sont relues (`reviews_section` → `summary`) alors que `v_recette_complete` les contient déjà. Le profil public (`myProfile()`) est lu séparément par 3 composants. | `home_controller.dart`, `recipe_infos/reviews_section.dart`, `profile/public_profile_card.dart`, `profile/public_profile_editor.dart`, `publish_recipe_page.dart` | C6 |
| P21 | Il y a deux façons d'appeler Supabase : des requêtes HTTP écrites à la main pour le catalogue, le client officiel partout ailleurs. | `services/supabase_catalog.dart` | C6 (priorité basse) |
| P22 | ✅ Tranché par D7 : l'enregistrement reste, `QuizScore` (inutilisé) est retiré. Les scores de quiz sont enregistrés (`saveQuizScore`), mais rien ne les relit. Les deux fonctions de lecture, qui renvoyaient toujours un résultat vide, ont été retirées en C1. Le modèle `QuizScore` (`models/user.dart`) est gardé en attendant D7. | `services/ecodiet_api.dart`, `pages/quiz_page.dart`, `models/user.dart` | décision D7 |
| P23 | Tranché par D6 : on continue à les demander. L'inscription collecte des mesures de santé (genre, date de naissance, taille, poids, poids visé) qui ne servent nulle part. Elles sont stockées dans `utilisateurs` et dans les métadonnées du compte, donc aussi dans le jeton de session. | `pages/create_account_page.dart`, migration `profil_utilisateur` | décision D6 |

### E. Code mort

| ID | Problème | Fichiers | Chantier |
|---|---|---|---|
| P24 | ✅ Résolu en C1. Méthodes de l'API jamais appelées : `getAllRecettes`, `syncLocalFavorites`, `renameFolder`, `getUserQuizScores`, `getBestQuizScore`, `getAllOccasions`, `getAllTempsBins`. Méthodes qui renvoient toujours `[]` mais sont appelées à chaque chargement de l'accueil : `getAllAllergenes`, `getAllRegimes`, `getAllTypesPlat`, `getAllEquipements`. | `services/ecodiet_api.dart`, `pages/home/home_controller.dart` | C1 |
| P25 | ✅ Résolu en C1. Modèles et champs inutilisés : `RecipeHistory` ; les 14 méthodes `toMap()` (`models/user.dart`, `models/recette.dart`), jamais appelées ; `RecipeDisplayModel.budgetEur`, toujours vide ; `typedef Recipe` (2 usages) ; `kDisableNetworkImages`, toujours faux. Le composant `FavoriteButton` n'est utilisé nulle part (`widgets/favorite_button.dart`, réexporté par `home_page.dart`). Restent aussi 9 traces de débogage `[FOLDER_DEBUG]` et `_debugFolders`. | `models/`, `pages/home/home_models.dart`, `widgets/favorite_button.dart`, `services/ecodiet_api.dart` | C1 |
| P26 | ✅ Résolu en C1 et C3. Fichiers orphelins : `lib/img/old/`, `lib/assets/icons/` (2 SVG non déclarés), `lib/.vscode/launch.json` (vide), `package-lock.json` (vide), `scripts/serve_build.ps1`. La dépendance `shared_preferences` n'est importée nulle part. `crypto` ne sert qu'à l'ancienne connexion (P3). | racine, `lib/`, `scripts/`, `pubspec.yaml` | C1, C3 |

### F. Organisation

| ID | Problème | Fichiers | Chantier |
|---|---|---|---|
| P27 | ✅ Résolu en C7 : `ecodiet_api.dart` (211 lignes) garde la configuration et l'état partagé ; chaque domaine est dans `services/api/` (session et profil, catalogue, favoris et dossiers, goûts, quiz). `ecodiet_api.dart` fait tout : configuration, trois systèmes de connexion, catalogue, favoris, dossiers, goûts, quiz. | `services/ecodiet_api.dart` | C7 (après C3 et C4) |
| P28 | ✅ Résolu en C7 : ces fichiers sont dans `services/` et `models/`. Des règles métier sont rangées dans des dossiers d'écrans. Il en résulte des imports croisés entre `home/` et `taste/`, et un service qui dépend d'un écran (voir §3). | `pages/home/recipe_filtering.dart`, `pages/home/home_models.dart`, `pages/taste/taste_logic.dart`, `pages/taste/taste_recommendation.dart`, `pages/recipe_infos/recipe_text.dart` | C7 |
| P29 | ✅ Résolu en C7 : palette `utils/app_colors.dart` (21 couleurs nommées, mêmes valeurs), 311 remplacements ; `SwipeColors` et les constantes d'`app_navigation` retirées. Restent écrites dans leur écran les teintes qui ne servent qu'une fois. 352 couleurs sont écrites en dur dans 43 fichiers. Les plus fréquentes : `0xFF2F6B3F` (116 fois), `0xFF1F2E1F` (63), `0xFFF5ECD9` (24), `0xFFF4A259` (24). Il n'existe que des palettes partielles : `SwipeColors` (`taste/swipe_card.dart`) et des constantes dans `widgets/app_navigation.dart`. | 43 fichiers de `lib/` | C7 |
| P30 | ✅ Résolu en C7 : modèles dans `models/quiz.dart` ; la carte de l'accueil utilise `QuizPreview`, l'écran du quiz une classe privée. Plusieurs classes portent le même nom : deux `Quiz` (`models/user.dart`, `pages/home/home_models.dart`), deux `QuizQuestion` (`models/user.dart`, `pages/quiz_page.dart`). Les modèles de quiz sont rangés dans `user.dart`. | | C7 |
| P31 | En partie résolu en C7 : `DietChip` et `AllergyChip` partagent une seule puce (seules les tailles diffèrent). Les autres ne sont pas strictement identiques (marges, icône, couleurs) : laissés, pour ne pas changer l'apparence. Des composants visuels proches ont été écrits plusieurs fois : au moins 9 sortes de « pastilles » (`_Chip`, `_Tag`, `MetaChip`, `ToggleChip`, `AllergyChip`, `DietChip`, `GenderChip`, `_RemovableChip`, `_HighlightChip`), des titres de section (`SectionHeader`, `_SectionTitle`), et des cartes de dossier dans `folder/folder_widgets.dart` et `profile/profile_widgets.dart`. | | C7 |
| P32 | Non traité en C7 : découper ces écrans ne les rendrait pas nettement plus lisibles sans risque ; à reprendre seulement si l'un d'eux doit changer. Certains écrans sont très longs : `publish_recipe_page` (1 179 lignes), `create_account_page` (1 089), `profile/profile_widgets` (1 014), `home_page` (917), `recipe_infos_page` (873), `home/filter_panel` (790), `home/recipe_filtering` (718), `quiz_page` (707). | | C7 |
| P33 | ✅ Résolu en C7 : une seule table des routes (`_routes`, avec `_directRoutes`), plus de variable `api` globale, indentation corrigée, un seul journal (`utils/app_log.dart`). Dans `main.dart` : les routes sont déclarées deux fois (`_initialRoutes` et la table des routes) ; une variable globale `api` ne sert que dans ce fichier ; l'indentation de `_initialize` est cassée. Il existe quatre `Logger()` (`main`, `ecodiet_api`, `profile_controller`, `folder_controller`). | `lib/main.dart` et autres | C7 |
| P34 | Le `README.md` est périmé : il présente encore Google comme source de données, Supabase comme désactivé, et cite des paquets absents. `.env.example` est à mettre à jour. La description de `pubspec.yaml` est encore celle du modèle (« A new Flutter project »). | `README.md`, `.env.example`, `pubspec.yaml` | C8 |

**Préférences de style, sans défaut constaté.** À ne traiter que si l'occasion se présente :
- le mélange de français et d'anglais dans les noms ;
- une classe d'erreur et un accès `userId` recopiés dans chacun des 4 services Supabase ;
- des couleurs et des icônes à l'intérieur des calculateurs ;
- quelques variables globales d'état.

### Ce qui est bien fait et doit être conservé

- Les migrations Supabase :
  - la sécurité ligne par ligne (RLS) est active partout ;
  - les droits sont accordés explicitement ;
  - les fonctions qui s'exécutent avec des droits étendus fixent `search_path` ;
  - les vues appliquent les droits de la personne qui les lit (`security_invoker`) ;
  - les règles sont vérifiées par la base elle-même.
- Les calculateurs, qui reposent sur des données externes, ont des tests et existent en une seule version.
- La séparation entre les calculs et l'affichage, et les contrôleurs testables.
- Les petits services Supabase, avec leurs messages d'erreur en français.
- Les garde-fous du déploiement : la construction refuse toute clé `sb_secret_`.
- L'analyse du code ne signale aucun problème.

---

## 5. Points de vigilance

- **Clés de stockage `bridge_local_…` et `bridge_session_…`** : les variables ont été renommées en C4, mais la valeur des clés ne doit pas changer (un commentaire le rappelle dans `ecodiet_api.dart`). Sinon, la session, les favoris et les dossiers déjà enregistrés sur l'appareil sont perdus.
- **Préférences et nom (P17)** : la reprise des anciennes copies de `user_state` (`_migrateLegacyState`) doit rester tant que des comptes peuvent en avoir. Si elle échoue (panne), les copies restent dans `user_state` et la reprise est retentée à la connexion suivante.
- **Lancement en local** : depuis C4, l'app ne démarre plus sans Supabase (écran « Configuration manquante »). Il faut la lancer avec `--dart-define=DATA_PROVIDER=supabase`, `--dart-define=SUPABASE_URL=…` et `--dart-define=SUPABASE_ANON_KEY=…`. On utilise la clé publique `anon`, jamais la clé secrète. Le documenter dans le README.
- **Migrations** : les commentaires de certaines migrations citent `database/`. Ne pas les modifier (voir §0).
- **Fausses API des tests** : `_FakeApi` (`home_controller_test`, `folder_controller_test`) doit suivre les méthodes retirées de `EcoDietApi`.

---

## 6. Décisions qui reviennent à l'utilisateur

| ID | Question | Recommandation | État |
|---|---|---|---|
| D1 | Le service Google Cloud Run tourne-t-il encore ? Si oui, il faut l'arrêter et supprimer la table des comptes `dim_utilisateur` dans BigQuery. C'est une action côté Google, à faire par l'utilisateur. | arrêter | décidé le 2026-12-11 : laissé de côté, jugé non important par l'utilisateur (rien n'est fait chez Google) |
| D2 | Corrections visibles : faire utiliser au filtre « Exclure un allergène » la même règle que les recommandations (P5) ; choisir un seul nom, « Végan » ou « Végétalien ». | oui pour P5 | décidé le 2026-12-11 : oui pour P5, « Végan » ; appliqué en C5 |
| D3 | `database/` et `server/auth/` : les supprimer (ils restent dans l'historique Git) ou les archiver ? | supprimer | décidé le 2026-12-11 : supprimer ; appliqué en C2 |
| D4 | Garder les dossiers des versions natives (`android`, `ios`, `macos`, `windows`, `linux`) ? Le site n'est publié que pour le web. | à décider | décidé le 2026-12-11 : les garder (une app mobile reste possible) |
| D5 | Garder la déconnexion automatique après 2 heures sans activité ? | à décider | décidé le 2026-12-11 : non, la session Supabase fait foi ; appliqué en C6 |
| D6 | Continuer à collecter les mesures de santé à l'inscription (P23) ? | ne plus les demander | décidé le 2026-12-11 : continuer à les demander (inscription inchangée) |
| D7 | Scores de quiz : les afficher, ou ne plus les enregistrer (P22) ? | à décider | décidé le 2026-12-11 : garder l'enregistrement, sans affichage ; modèle `QuizScore` retiré |

---

## 7. Plan de nettoyage

| Chantier | Objet | Risque | Dépend de | État |
|---|---|---|---|---|
| C1 | Code mort et fichiers orphelins | faible | aucun | fait |
| C2 | Fichiers obsolètes hors de l'app | faible | D3 (et D4) | fait |
| C3 | Retirer l'ancienne connexion et server/auth | moyen | aucun | fait |
| C4 | Retirer le pont Google des données | moyen | C3 | fait |
| C5 | Une seule version de chaque règle métier | moyen | D2 pour P5 | fait |
| C6 | Une seule source pour chaque donnée | moyen | C4 ; D5 | fait |
| C7 | Rangement : dossiers, API découpée, couleurs, noms | faible | C4, C5 | fait (sauf P32) |
| C8 | Documentation et finitions | faible | les autres | fait (restent des décisions, voir C8) |

### C1 — Code mort et fichiers orphelins (P24, P25, P26, P22)
- [x] Retirer de `EcoDietApi` les méthodes jamais appelées (liste en P24). Les modèles `Occasion`, `TempsBin`, `Regime`… sont gardés, car `RecetteComplete` s'en sert. `QuizScore` est gardé en attendant D7.
- [x] Retirer `getAllAllergenes`, `getAllRegimes`, `getAllTypesPlat` et `getAllEquipements`, ainsi que leur usage dans `HomeController` (`_HomeDataCache`, `_utensilOptionsFromRef`, `_allergenOptionsFromRef`). `_dietOptionsFromRef` reste : il est rempli à partir des recettes.
- [x] Retirer `FavoriteButton` et son `export` dans `home_page.dart`.
- [x] Retirer `RecipeHistory`, les méthodes `toMap()` jamais appelées, `budgetEur`, `typedef Recipe` et `kDisableNetworkImages`.
- [x] Retirer `_debugFolders` et les `debugPrint('[FOLDER_DEBUG]…')`. En mode debug, ces traces affichaient aussi l'e-mail de l'utilisateur.
- [x] Supprimer `lib/img/old/`, `lib/assets/icons/`, `lib/.vscode/`, `package-lock.json` et `scripts/serve_build.ps1`.
- [x] Retirer `shared_preferences` de `pubspec.yaml`. Il reste dans `pubspec.lock`, comme dépendance indirecte de `supabase_flutter`.

*Le chantier est fini quand* l'analyse et les tests passent, sans aucune différence visible.

### C2 — Fichiers obsolètes hors de l'app (P10), après D3
- [x] `server/auth/` : supprimé (D3).
- [x] `database/` : supprimé. Références mises à jour dans `supabase/README.md`, `README.md`, `MIGRATION_SUPABASE.md` et `taste_recommendation.dart`. Les migrations, qui le citent dans leurs commentaires, ne sont pas modifiées.
- [x] Scripts obsolètes supprimés : `export_bigquery_etapes.ps1`, `export_catalogue_bigquery.py`, `generate_supabase_seed.ps1`, `generate_supabase_etapes_sql.ps1`.
- [x] `firebase.json`, `netlify.toml` et `web/_redirects` supprimés (l'app utilise des adresses en `#/`, aucune redirection n'est nécessaire sur GitHub Pages ou Vercel).
- [x] Dossiers natifs : gardés (D4).

Tout reste récupérable dans l'historique Git. Plus aucune référence à ces fichiers en dehors des migrations, de `MIGRATION_SUPABASE.md` (historique), d'un commentaire de `vercel_build.sh` (historique) et de ce fichier.

### C3 — Retirer l'ancienne connexion et server/auth (P3, P11, une partie de P9)
- [x] Dans `login`, `register`, `restoreSession`, `logout`, `requestPasswordReset` et `confirmPasswordReset` : ne garder que le chemin Supabase. Sans Supabase, la connexion et l'inscription répondent « … indisponible pour le moment. ».
- [x] Supprimer les empreintes de mot de passe (`_matchesStoredPasswordHash`, `_hashPassword*`), le client server/auth (`_authCall`, `_authPreferencesRow`, `_authErrorMessage`, `_authAvailable`, `_userFromAuth`, `_loginWithAuthService`, `_fetchAuthCatalogRows`, `usesAuthService`, `sessionToken`, `isSessionTokenValid`, `authHttpClient`) et la lecture de `AUTH_URL` dans `main.dart`. `ApiResult` est gardé : Supabase s'en sert.
- [x] Supprimer aussi toutes les lectures de `dim_utilisateur` (connexion, préférences, pseudo et e-mail disponibles).
- [x] Retirer `User.passwordHash` et `mot_de_passe` de `models/user.dart`, puis la dépendance `crypto`.
- [x] Remplacer `test/auth_service_client_test.dart` par `test/password_reset_screens_test.dart` (les deux écrans, avec une fausse API). Les vérifications du compte qui n'existaient que pour server/auth ont été reportées dans `supabase_account_test.dart` et `supabase_catalog_test.dart`.

*Le chantier est fini quand* `grep -rn "dim_utilisateur\|_authCall\|AUTH_URL\|md5\|sha1" lib test` ne trouve plus rien.

### C4 — Retirer le pont Google des données (P1, P2, le reste de P9)
- [x] Dans `main.dart`, supprimer l'exigence `GCP_BRIDGE_URL`, la lecture de `GCP_BRIDGE_URL` et `GCP_BRIDGE_API_KEY`, et `configureDataBridge`. Sans Supabase configuré, afficher l'erreur de configuration qui existe déjà.
- [x] Dans `ecodiet_api.dart`, supprimer tout ce qui dépend de `_useGcpBridge` :
  - les fonctions `_bridge*` et leurs caches ;
  - `getRecettesPreview` et `getRecetteById`, avec le repli vers les tables BigQuery ;
  - la branche pont de `getAllIngredients`, des swipes, des favoris et des dossiers ;
  - `kGcpImageBaseUrl` et `isBridgeMode`.
- [x] Remplacer chaque repli par un échec clair. Fait ainsi : `getAllRecettesPreview` lève « Catalogue indisponible pour le moment. », que l'accueil, les goûts et la publication affichent ou ignorent déjà ; la fiche renvoie `null` ; les ingrédients, une liste vide. Sans Supabase, les photos n'ont plus d'adresse.
- [x] Retirer la condition `!_useGcpBridge` de `saveUserPreferences` (voir §5).
- [x] Remplacer les messages « data bridge » et « Cloud Run » (`home_controller.dart`, `ecodiet_api.dart`).
- [x] Dans `assets/env.development`, `assets/env.production` et `.env.example`, ne garder que `DATA_PROVIDER=supabase`.
- [x] Mettre à jour les tests qui mentionnent le pont.
- [x] En plus : `RecettePreview.fromMap` (lecture des tables BigQuery) et `_splitRawListText` retirés, car ils ne servaient qu'au pont.

*Le chantier est fini quand* `grep -rniE "bridge|bigquery|cloud run|gcp" lib test` ne trouve plus que les clés de stockage gardées volontairement (voir §5).

### C5 — Une seule version de chaque règle métier (P4, P5, P6, P12 à P15)
Pour chaque règle, écrire d'abord un test qui fixe les résultats actuels, puis faire converger vers la référence du §2.
- [x] Allergies : `buildRecommendedRecipes` utilise `isRecipeAllowed`. Le filtre du panneau aussi (D2). La règle est rangée dans `recipe_filtering.dart` ; `taste_logic` la réexporte.
- [x] Retirer « Sans gluten » et « Sans lactose » de `fallbackDiets` (P4). Cela ne change rien à l'écran quand des recettes sont chargées.
- [x] Régime : une seule lecture (`dietLevelFromLabel`, `requiredDietLevel`) et un seul nom, « Végan » (D2).
- [~] Ingrédients : `taste_logic`, `ingredientFilterLabel` et `productName` partagent la table d'accents de `ingredient_text.dart`. `recipe_draft.ingredientLine` est renommée `composeIngredientLine`. **Pas fait volontairement** : fusionner leurs découpages changerait les libellés des filtres d'ingrédients, ce que ce chantier devait éviter. À ne reprendre que si un écart gêne vraiment.
- [x] Accents : une seule table (`removeAccents`).
- [x] Objectif : `goalOptions` est construit à partir de `UserGoal`.
- [x] Pseudo : `social_service.isPseudoAvailable` suit la règle de `supabase_account` (en cas de doute, la base tranche).
- [x] E-mail : `email_validator` partout.
- [~] Mot de passe : espaces retirés de la même façon partout (page du nouveau mot de passe et `confirmPasswordReset`). **Reste** le minimum de 8 dans Supabase (`config.jsonc` et tableau de bord) : opération distante, avec l'accord de l'utilisateur.
- [x] Libellés : `taste_logic` réutilise `utils/text_labels.dart` (`tagDisplayLabel`, `typeDisplayLabel`, `capitalizeFirst`).

### C6 — Une seule source pour chaque donnée (P7, P16 à P21)
- [x] Favoris : une seule source lue par les écrans (`FavoritesService`) et un seul geste (`setFavorite`). `RecipeDisplayModel.isFavorite` est retiré.
- [~] Préférences : une seule source, `utilisateurs`, avec reprise unique des valeurs de `user_state` (`_migrateLegacyState`). Le nom suit la même règle. **Reste** : l'objet typé (régime, allergies) à la place de `UserPreference(label, value)`. Il touche l'accueil, le swipe, le profil et les règles d'allergies : à faire dans C7 ou plus tard.
- [x] Un seul cache du catalogue : celui de l'API. « Rafraîchir » le vide.
- [x] Session : la session Supabase fait foi, plus de règle des 2 heures (D5).
- [x] Afficher les erreurs au lieu de les taire (P7).
- [~] Requêtes en double (P20) : `utilisateurs` lu une seule fois. Avis et profil public laissés volontairement (voir P20).
- [ ] Optionnel : passer `supabase_catalog.dart` au client Supabase officiel (P21). Pas fait : priorité basse.

### C7 — Rangement sans changement de comportement (P27 à P33)
- [x] Sortir les règles métier de `pages/` :
  - `recipe_filtering`, `taste_logic`, `taste_recommendation` et `recipe_text` vont dans `lib/services/` ;
  - `home_models.dart` va dans `lib/models/`.

  On ne fait que déplacer et corriger les imports.
- [x] Découper `ecodiet_api.dart` en quelques fichiers par domaine : session, catalogue, favoris et dossiers, goûts, quiz. `EcoDietApi()` reste le point d'entrée, pour que les écrans n'aient pas à changer.
- [x] Créer une palette unique de couleurs nommées, avec les mêmes valeurs, et remplacer les couleurs écrites en dur, `SwipeColors` et les constantes d'`app_navigation`.
- [x] Déplacer les modèles de quiz dans `models/quiz.dart` et supprimer les doublons `Quiz` et `QuizQuestion`.
- [~] Fusionner uniquement les composants visuels strictement identiques (P31).
- [ ] Découper les plus gros écrans (non fait, voir P32) seulement si cela les rend plus lisibles (P32).
- [x] `main.dart` : une seule déclaration des routes, plus de variable globale `api`, indentation corrigée, un seul `Logger`.
- [x] `relativeDate` va dans `utils/`.

### C8 — Documentation et finitions (P8, P34)
- [x] Réécrire `README.md` : Supabase, lancement en local, structure, déploiement.
- [x] Mettre à jour la description de `pubspec.yaml`. `.env.example` était déjà à jour depuis C4 (seulement `DATA_PROVIDER` et les deux valeurs Supabase).
- [x] Marquer la phase 7 de `MIGRATION_SUPABASE.md` : partie code faite ; restent les opérations chez Google, Vercel et Supabase.
- [ ] **À proposer à l'utilisateur** (P8) : lancer analyse et tests aussi sur `beta` et sur les demandes de fusion. Il suffirait d'un petit workflow GitHub séparé (sans publication). Pas fait : cela change la CI distante, donc seulement avec son accord.
- [x] Lister les branches distantes, état au moment du clonage (rien n'a été supprimé) :

  | Branche | Dernier commit | Commits absents de `main` | Constat |
  |---|---|---|---|
  | `Esteban`, `Fabien` | 19/11/2025 | 0 | entièrement dans `main` : supprimables sans perte |
  | `migration-supabase` | 09/12/2026 | 0 | entièrement dans `main` : supprimable sans perte |
  | `beta` | 10/12/2026 | 0 | branche de la bêta, à garder |
  | `fix/catalogue-pagination` | 09/12/2026 | 1 | récente, à examiner |
  | `kcal-pipeline-handoff` | 11/12/2026 | 1 | récente, à examiner |
  | `valentin-cloud` | 18/11/2026 | 1 | à examiner |
  | `Valentin` | 18/11/2026 | 13 | à examiner avec son auteur |
  | `Lili` | 29/04/2026 | 6 | ancienne, à examiner avec son autrice ou son auteur |
  | `Gabriel` | 08/04/2026 | 3 | ancienne, à examiner |
  | `gd/desktop` | 25/02/2026 | 3 | ancienne, à examiner |
  | `copilot/add-quiz-navigation-feature` | 10/12/2025 | 3 | ancienne, à examiner |

  Les branches récentes ont pu avancer depuis le clonage. Supprimer une branche se fait sur GitHub, avec l'accord de l'utilisateur.
- [x] Bilan final : ci-dessous. Garder ou non ce fichier dans le dépôt reste à décider par l'utilisateur.

### Bilan du nettoyage (11/12/2026)

Fait, dans le dossier local seulement (aucun commit, rien d'envoyé) : C1, C3, C4, C5, C6, C7 (sauf P32), C8 (sauf le point CI). L'app a été essayée en local sur la bêta, avec et sans compte : tout fonctionne ; un défaut des favoris trouvé pendant l'essai a été corrigé.

Reste, et demande une décision ou une opération à distance :
- **C2** : fait après D3 (suppression) ; D4, D6 et D7 décidés.
- **D1** : laissé de côté (Google jugé non important). Toutes les décisions sont prises.
- **Opérations à distance** : minimum de 8 caractères pour les mots de passe dans Supabase (C5), phase 7 de `MIGRATION_SUPABASE.md` côté Google et Vercel, CI sur `beta` (P8), branches obsolètes.
- **Facultatif, plus tard** : objet typé des préférences (C6), P21 (client Supabase officiel), découpage des gros écrans (P32).
- **Envoyer ce travail** : tout est dans le dossier local, non commité. Le relire, puis le commiter et l'envoyer sur `beta` d'abord est la suite naturelle, quand l'utilisateur le décide.

---

## 8. Journal d'avancement

Ajouter une ligne à la fin de chaque session : ce qui a été fait, ce qui reste en cours, et le résultat des vérifications.

| Date | Chantier | Fait / reste | Vérification |
|---|---|---|---|
| 2026-12-11 | Audit | Audit en lecture seule et création de ce fichier. Aucun code modifié. | analyse : aucun problème ; tests : 313 réussis, 5 ignorés |
| 2026-12-11 | C1 | Code mort et fichiers orphelins retirés : 484 lignes en moins, aucun changement visible. P4 revu à la baisse (voir §4). | analyse : aucun problème ; tests : 313 réussis, 5 ignorés |
| 2026-12-11 | C3 | Ancienne connexion, client server/auth, lectures de `dim_utilisateur` et `crypto` retirés (environ 430 lignes en moins dans `ecodiet_api.dart`). Aucun changement pour le site public, qui utilise Supabase. Tests : les 17 tests de `auth_service_client_test.dart` sont retirés ; 11 ne vérifiaient que server/auth ou le jeton maison et avaient déjà leur équivalent Supabase dans `supabase_account_test.dart`. Ont été ajoutés : 2 tests des écrans de mot de passe, 4 tests de synchronisation du compte (préférences et nom envoyés, compte vide, données illisibles, favoris lus dans le catalogue) et 1 test de regroupement des requêtes du catalogue. Le test « fiche : repli texte brut » n'a pas été repris : ce repli n'existait que pour server/auth. | analyse : aucun problème ; tests : 303 réussis, 5 ignorés |
| 2026-12-11 | C4 | Pont Google retiré des données : `configureDataBridge`, toutes les fonctions `_bridge*`, `getRecettesPreview`, `getRecetteById`, `kGcpImageBaseUrl`, `isBridgeMode`, la lecture de `GCP_BRIDGE_URL`. `ecodiet_api.dart` passe de 2 238 à 1 492 lignes. Les fichiers `assets/env.*` ne contiennent plus l'adresse du pont. Le site public et la bêta ne changent pas (ils passent déjà Supabase au build). En local, il faut désormais les options `--dart-define` de Supabase (voir §5). Tests : celui du repli vers le pont est remplacé par deux tests « sans Supabase » et « Supabase en panne » (aucune autre source contactée). Reste dans la documentation (README, MIGRATION_SUPABASE.md) : C8. | analyse : aucun problème ; tests : 304 réussis, 5 ignorés |
| 2026-12-11 | C5 | Règles métier unifiées (décision D2 prise : filtre allergènes complet, « Végan »). Changements visibles voulus : « Exclure un allergène » écarte aussi les recettes dont les ingrédients contiennent l'allergène (cake à la farine pour « Gluten ») ; « Végan » à l'inscription, dans le profil et le profil de goûts ; « Œuf » au lieu de « Œufs » dans la liste d'allergènes du swipe ; types de plat accentués dans le profil de goûts ; les recommandations ne retombent plus sur toute la liste quand rien ne convient. Restent : découpage des ingrédients (laissé volontairement) et minimum de 8 caractères dans Supabase (distant). Tests : celui qui fixait le repli des recommandations est remplacé ; 8 tests ajoutés. | analyse : aucun problème ; tests : 312 réussis, 5 ignorés |
| 2026-12-11 | C6 | Une source par donnée (décision D5 prise : plus de déconnexion après 2 heures). Favoris : un seul geste, `RecipeDisplayModel.isFavorite` retiré. Catalogue : un seul cache, dans l'API. Régime, allergies et nom : seulement dans `utilisateurs`, avec reprise unique des copies de `user_state`. Erreurs désormais signalées : profil non enregistré, quiz non chargé ; une question de quiz sans bonne réponse est écartée. L'objectif et les préférences sont lus en une seule requête. Restent : l'objet typé des préférences, P21 (optionnel), et deux lectures d'avis et de profil laissées volontairement. Tests : 4 tests de synchronisation du compte réécrits ou ajoutés, plus 1 test d'objectif, 1 de session et 1 de quiz. | analyse : aucun problème ; tests : 318 réussis, 5 ignorés |
| 2026-12-11 | Test local | App lancée en local sur la bêta Supabase, avec un compte connecté. Vérifiés : accueil, filtres (allergène, Végan), fiche recette, quiz, favori ajouté puis retiré (conservé après rechargement), profil, formulaires du profil (sans enregistrer), swipe de goûts (ouvert sans swiper), écran de publication (sans publier). Aucune erreur dans la console. Défaut trouvé et corrigé, déjà présent avant le nettoyage : un favori retiré depuis une fiche restait affiché dans l'onglet Favoris jusqu'au rechargement. La liste suit maintenant `FavoritesService` (`folder_controller.dart`). 1 test ajouté. | analyse : aucun problème ; tests : 319 réussis, 5 ignorés |
| 2026-12-11 | C7 | Rangement sans changement visible. Règles métier déplacées dans `services/` (`recipe_filtering`, `taste_logic`, `taste_recommendation`, `recipe_text`) et `models/home_models.dart`. `ecodiet_api.dart` découpé en `services/api/` (5 fichiers par domaine, `EcoDietApi()` inchangé ; vérifié qu'aucune ligne de code n'a été perdue). Palette `AppColors` (311 couleurs remplacées). Modèles de quiz dans `models/quiz.dart`, doublons renommés (`QuizPreview`). `relativeDate` dans `utils/`. `main.dart` : une table des routes, plus de `api` global, un seul journal. `DietChip`/`AllergyChip` partagent une puce. Non fait : découpage des gros écrans (P32). App recompilée et revue sur la bêta (accueil, swipe, profil) : identique, aucune erreur. | analyse : aucun problème ; tests : 319 réussis, 5 ignorés |
| 2026-12-11 | C8 | `README.md` réécrit (Supabase, lancement local, déploiement, structure), description de `pubspec.yaml`, phase 7 de `MIGRATION_SUPABASE.md` mise à jour (partie code faite). Branches distantes listées (rien supprimé). Bilan final ajouté. Proposition en attente : CI sur `beta` et les demandes de fusion. | documentation seulement ; tests : 319 réussis, 5 ignorés |
| 2026-12-11 | Décisions et C2 | D3 : `server/`, `database/`, 4 scripts BigQuery/Windows, `firebase.json`, `netlify.toml`, `web/_redirects` supprimés (récupérables dans Git), références mises à jour. D4 : dossiers natifs gardés. D6 : mesures de santé toujours demandées. D7 : score de quiz toujours enregistré, `QuizScore` inutilisé retiré. Reste D1. | analyse : aucun problème ; tests : 319 réussis, 5 ignorés |
