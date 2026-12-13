# Feuille de route

1. Le **chantier d'architecture**, terminé sur sa branche, pas encore fusionné dans `beta` : tout ce qui suit, jusqu'au journal.
2. Les [fonctions](#fonctions) faites et à venir : à la fin.

## Le chantier d'architecture

Rangement du projet, décidé après l'audit du 12/12/2026 et validé par l'utilisateur le 13/12/2026. Le résultat est décrit dans [ARCHITECTURE.md](ARCHITECTURE.md) ; ici, le suivi.

**But** : une place évidente pour chaque fichier, sans rien changer au design, au comportement, aux données ni aux déploiements.

## Reprendre le travail

Les étapes du chantier sont faites. Restent la fusion dans `beta` puis l'envoi, deux décisions de l'utilisateur, et les défauts de [« Hors chantier »](#hors-chantier), du plus important au moins important.

Méthode suivie, une étape par session, chaque session avec un contexte neuf :

1. Lire [CLAUDE.md](../CLAUDE.md), puis ce fichier. Faire la première étape « à faire » du tableau, et elle seule.
2. Vérifier la branche (`chantier-architecture`) et que les contrôles passent avant de commencer.
3. À la fin : contrôles, relecture indépendante si l'étape la demande, puis mettre à jour ici l'état, les mesures et le journal.
4. Montrer le résultat à l'utilisateur et demander son accord pour le commit. Aucun commit, aucun envoi sans cet accord.

L'utilisateur n'est pas développeur : lui expliquer en français simple, avec des exemples.

## État

| # | Étape | Sessions | Relecture | État |
|---|---|---|---|---|
| 0 | Préalables | 1 | non | **fait** (13/12/2026) |
| 1 | Filet de sécurité | 2 | non | **fait** (13/12/2026) |
| 2 | Logique à sa place | 1 | oui | **fait** (13/12/2026) |
| 3 | Grand déplacement | 1 | oui | **fait** (13/12/2026) |
| 4 | Pièces partagées | 1 | oui | **fait** (13/12/2026) |
| 5 | Contrôleurs du fil, du profil d'un membre et du quiz | 3 | oui, pour chacun | **fait** (13/12/2026) |
| 6 | Finitions du code | 1 | oui | **fait** (13/12/2026) |
| 7 | Documentation | 1 | non | **fait** (13/12/2026) |
| 8 | Contrôle final | 1 | globale | **fait** (13/12/2026) |

## Mesures

| Indicateur | Départ | Maintenant | Objectif |
|---|---|---|---|
| Tests réussis (ignorés) | 818 (5) | 1 068 (5) | aucun perdu |
| Code exécuté par les tests (`flutter test --coverage`) | 89,4 % | 97,2 % | 92 % |
| `quiz_page` / `feed_page` / `user_profile_page` | 9 / 38 / 56 % | 100 / 98 / 100 % | 75 % |
| `main.dart` / `login_page` | 33 / 64 % | 77 / 100 % | 75 % |
| Pages hors de leur dossier | 12 | 0 | 0 |
| Liens entre dossiers d'écrans | 21 | 5 | 5 |
| Contrôleurs qui importent une page | 1 | 0 | 0 |
| Modèles qui importent un service d'accès aux données | 1 | 0 | 0 |
| Cycles d'imports | 1, admis | 1, admis | 1, admis |
| Fichiers de test à plat | 61 | 2 | 2 ou 3 |
| `CLAUDE.md` | 1 655 mots | environ 1 300 : les règles de sécurité restent mot pour mot | environ 1 000 |

## Architecture visée

```
lib/
├── main.dart     démarrage seulement
├── app/          adresses, thème, onglets, navigation
├── pages/<x>/    un écran = un dossier, page comprise
├── widgets/      pièces App… ; recipe/ (carte, badges) ; account/ (avatar, choix, objectif, profil public, dossier)
├── rules/        calculs et règles, sans réseau
├── services/     Supabase, stockage, favoris ; api/
├── models/       descriptions de données
└── utils/        couleurs, styles, textes, journal
assets/           data/, fonts/, logo/
test/             app/, pages/, rules/, services/, widgets/, helpers/
```

Sens des dépendances : `main → app → pages → widgets → services → rules ↔ models → utils`. On peut sauter un niveau vers la droite, jamais revenir vers la gauche. `rules` et `models` se connaissent : une recette affichée porte ses scores.

Les pièces `App…` ne connaissent ni données ni compte. Dans `widgets/`, seuls deux parcours de `account/` appellent l'API : `goal_picker` et `public_profile_editor`.

Liens entre écrans admis, et eux seuls depuis l'étape 4 : `create_account/taste_step` → `taste/taste_summary` et `taste/taste_swipe_deck` ; `home_page` et `profile_page` → `taste/taste_entry` ; `profile_controller` → `home/home_controller` (vidage du cache).

**Ne bougent pas** : `assets/data/`, `assets/fonts/`, `scripts/`, `supabase/`, `web/`, `android/`, `ios/`, les adresses des pages (surtout `/reset_password`, utilisée par les e-mails), les clés de stockage, le nom du paquet.

## Étapes

### 0. Préalables : fait

`beta` en ligne vérifiée (`dcc0917`, identique à la copie locale). Étiquette locale `avant-chantier-architecture` sur ce commit ; branche locale `chantier-architecture`.

### 1. Filet de sécurité

Figer le comportement actuel. **`lib/` ne change pas.** Si un défaut apparaît, le noter dans « Hors chantier », sans le corriger.

- **Session 1, écrans (faite)** : tests de caractérisation du quiz (réponse, résultat, score, reprise), du fil (compte sans abonnement, recettes suivies, hors connexion au compte), du profil d'un membre (suivre, ne plus suivre, listes), de la connexion (réussie, refusée), des onglets et des adresses de `main.dart`. Réutiliser `fake_account.dart` et `fake_recipe_api.dart`.
  - Fichiers : `quiz_page_test`, `feed_page_test`, `login_page_test`, `main_test` (nouveaux), `user_profile_page_test` (complété). `FakeAccount` sait maintenant répondre pour le quiz, les autres membres et les abonnements, refuser une action et retenir ses réponses.
  - Non testé : le démarrage réussi de `BootstrapApp`, qui demande une vraie initialisation de Supabase. Seul son écran d'erreur l'est.
- **Session 2, garde-fous (faite)** :
  - `test/data/ingredients_attendus.json` : 366 lignes d'ingrédients et leurs résultats, écrits par `scripts/echantillon_ingredients.py` à partir des scripts Python. `ingredient_rules_parity_test` les compare à l'app partout (texte, saison, carbone) ; la comparaison sur toute la base reste, ignorée sans `BDD/`. `nutrition_mapping.py` ne classe aucune ligne : rien à comparer pour lui.
  - `test/architecture_test.dart` lit `lib/` et la documentation, et contrôle :
    1. `services/`, `models/`, `utils/` et `widgets/` n'importent jamais `pages/`, ni `app/` (ajouté à l'étape 2) ;
    2. `models/` n'importe pas `ecodiet_api` ;
    3. `Supabase.instance` seulement dans `main.dart`, `supabase_flutter` seulement dans `services/` et `main.dart` ;
    4. aucun `*_controller.dart` n'importe un `*_page.dart` ;
    5. aucun cycle d'imports, sauf `ecodiet_api` ↔ `favorites_service` ;
    6. liens entre dossiers d'écrans : liste des 21 liens actuels (le contrôleur qui importe une page est compté par la règle 4) ;
    7. liens et chemins cités dans la documentation (hors `docs/archives/`) existants. Dans ce fichier-ci, seuls les liens et les chemins complets (qui commencent par `lib/`, `test/`…) sont contrôlés : il nomme aussi les fichiers d'avant et d'après.

    Chaque exception actuelle est écrite dans une liste ; le test échoue aussi quand une exception ne sert plus, pour que la liste ne fasse que diminuer. Aux étapes 2 à 4, un fichier déplacé change de nom dans ces listes : corriger la ligne, sans en ajouter.

Terminé quand : quiz et fil à 70 % au moins, tous les tests verts, `git diff` vide sur `lib/`.

### 2. Logique à sa place : fait

- `taste_swipe_page.dart` (`SwipeSession`, `loadSwipeSession`, `saveSwipeResult`) → `services/taste_session.dart`.
- `ecodiet_api.dart` (`recipeImageUrl`, `recipeImageBaseUrl`, `kMarmitonImageBaseUrl`) → `utils/recipe_image.dart`.
- `home_models.dart` → `models/recipe_display.dart` (`RecipeDisplayModel`) et `models/recipe_filters.dart` (filtres et tri) ; `QuizPreview` → `models/quiz.dart`. `home_page.dart` ne réexporte plus ces modèles.
- `main.dart` → `app/app_routes.dart` (`appRoutes`, `directRoutes`), `app/app_theme.dart` (`buildAppTheme`, thème identique) et `app/main_tabs_page.dart` (`MyHomePage` devient `MainTabsPage`). `main.dart` garde le démarrage, l'écran d'erreur et l'app, dont le choix de la première page et le lien `/reset_password`.
- Code mort retiré : `HomeController.recommendationReasonFor` avec `_reasons` et `_alreadyLiked`, `HomeController.isLoggedIn`, commentaire orphelin avant `_logIgnored`.
- Code sans effet mais **gardé**, car des tests s'en servaient (retiré à l'étape 6) : `QuizPage.description`, argument `title` envoyé à `/recipe`, et, depuis le retrait ci-dessus, `recommendationReason`, `Recommendations.reasons` et `Recommendations.alreadyLiked` (`taste_recommendation.dart`).

Les exceptions 2 et 4 du test d'architecture sont vides.

### 3. Grand déplacement : fait

Déplacé avec `git mv`, **sans autre changement que les chemins**, en trois lots prévus pour trois commits :

1. `lib/pages/` : chaque `x_page.dart` dans `x/` ; `taste_swipe_page` → `taste/`, `all_recipes_page` → `home/`. Quatre liens entre écrans disparaissent : leurs deux bouts sont maintenant dans le même dossier.
2. `lib/rules/` : `carbon_calculator`, `season_calendar`, `nutrition_calculator`, `micronutrients`, `goal_fit`, `ingredient_text`, `recipe_text`, `recipe_filtering`, `taste_logic`, `taste_recommendation`, `recipe_draft` ; `widgets/app_navigation` → `app/` ; logos, de `lib/` → `assets/logo/`. `currentTab` sort de `app_navigation` et va dans `utils/current_tab.dart` (voir « Décisions ») : seule ligne de code déplacée d'un fichier à l'autre.
3. `test/` : mêmes dossiers que `lib/`, et `helpers/` pour `fake_account`, `fake_recipe_api` et `lines`. Restent à la racine `architecture_test` et `error_handling_test`, qui lisent tout `lib/`. `test/data/` ne bouge pas.

Test d'architecture : la règle 1 couvre aussi `rules/`, et interdit à une page d'importer `app/`. Deux règles de plus :

8. toute page est dans le dossier de son écran ;
9. `rules/` n'importe ni `services/`, ni `pages/`, ni `widgets/`.

### 4. Pièces partagées : fait

- `widgets/recipe/` : `recipe_card`, `carbon_badge`, `health_badge`, `season_badge`.
- `widgets/account/` : `profile_avatar`, `public_profile_editor`, `goal_picker`, `folder_dialogs`, et `account_choices` (`GoalCard`, `DietChip`, `AllergyChip`, pris dans `onboarding_widgets`).
- `models/account_options.dart` : `onboarding_options`, sauf `onboardingStepTitles`, qui reste à l'inscription : il rejoint `onboarding_layout`, seul fichier à s'en servir.
- Restent à leur place : `recipe_grid` dans `pages/home/` (accueil et « Voir tout » seulement) et `GenderChip` à l'inscription (il n'utilise pas la base des puces régime et allergie, partie avec elles dans `account_choices`).
- Tests : `folder_dialogs_test` → `test/widgets/`. `home_cards_test` reste dans `test/pages/` : il couvre aussi la carte du quiz, propre à l'accueil.

Test d'architecture : la règle 6 n'admet plus que les 5 liens prévus. Une règle de plus :

10. dans `widgets/`, seuls `goal_picker` et `public_profile_editor` importent `services/`.

### 5. Contrôleurs du fil, du profil d'un membre et du quiz : fait

- **Session 1, le fil (faite)** : `feed_controller.dart` tient le chargement, l'accès, l'erreur et le favori ; `feed_page.dart` garde l'affichage, la navigation et les messages. `feed_page_test` et `feed_post_test` n'ont pas changé.
- **Session 2, le profil d'un membre (faite)** : `user_profile_controller.dart` tient le chargement, l'abonnement, l'état « occupé » et la lecture des deux listes ; `user_profile_page.dart` garde l'affichage, la navigation, les messages et l'ouverture de l'éditeur de profil public, que le contrôleur demande par `ensureProfile`. `user_profile_page_test` n'a pas changé.
- **Session 3, le quiz (faite)** : `quiz_controller.dart` tient le chargement, la partie en cours, le score et son envoi ; `quiz_page.dart` garde l'affichage, les couleurs des réponses, la demande avant de quitter et les messages de résultat. `quiz_page_test` et `quiz_navigation_test` n'ont pas changé.

Une page par session, sur le modèle de `folder_controller.dart` : contrôleur sans widget ni `BuildContext`, API injectable, test dédié. **Ne pas redécouper l'affichage** : le style « Doux » le refera. Terminé quand : ces pages n'appellent plus `EcoDietApi`, `social` ni `reviews` directement, et sont couvertes à 75 %.

Test d'architecture, une règle de plus :

11. dans les écrans de cette étape, seul le contrôleur importe `ecodiet_api`. Le fil, le profil d'un membre et le quiz y sont (liste `screens` du test).

### 6. Finitions du code : fait

- **Libellés** : `ingredientFilterLabel`, `withAccents`, `normalizeAscii`, `asciiFilterLabel` et leurs aides → `rules/filter_labels.dart`, déplacés mot pour mot. `recipe_filtering.dart` les importe, jamais l'inverse ; il passe de 803 à 534 lignes et garde allergies, régimes, filtres et tri, inchangés.
- **Nom trompeur** : `recipe_draft` → `draft_ingredients` (et son test). `RecipeDraft` est dans `recipe_publisher.dart`.
- **Doublons** :
  - ouverture d'une fiche : `openRecipe` (`widgets/recipe/open_recipe.dart`), pour le fil, la carte de recette et les dossiers. `my_recipes_section` et `publish_recipe_page` gardent la leur : pas de `description`, et la seconde remplace la page ;
  - pluriels : `countLabel` dans `public_profile_card`, `filter_panel`, `recipe_preview_card` et `recipe_card`. `_stat` (`user_profile_page`) reste : il affiche le nombre et le mot dans deux styles ;
  - tri par date : `_newestFirst`, dans `catalog_api`.
- **Onglets** : `AppTab` (`utils/current_tab.dart`) est la seule liste : ordre, noms, icônes de l'ordinateur et du téléphone (différentes, gardées). Plus aucun numéro écrit ailleurs dans `lib/` ; ajouter un onglet sans sa page est une erreur de compilation.
- **Tests renommés** : `onboarding_test` → `password_strength_test`, `supabase_account_test` → `ecodiet_api_test`.

**Code sans effet gardé à l'étape 2 : retiré**, avec l'accord de l'utilisateur, pour un commit à part : `QuizPage.description` et l'argument envoyé par `quiz_card`, l'argument `title` envoyé à `/recipe`, `recommendationReason`, `Recommendations.reasons` et `Recommendations.alreadyLiked`. Aucun test supprimé ; modifiés : `quiz_navigation_test`, `home_page_test`, `profile_page_test`, `publish_recipe_page_test`, `open_recipe_test`, `main_test` et `taste_recommendation_test` (un test y change aussi de nom). Conséquence, laissée telle quelle : le titre rendu par `PublishRecipeController.publish` ne sert plus qu'à son test.

### 7. Documentation : fait

- `docs/ARCHITECTURE.md`, nouveau : écrans et tests, dossiers, sens des dépendances, rangement, vocabulaire, pièces communes, décisions.
- `docs/ROADMAP.md` : accueille la feuille de route des fonctions, qui était dans `BETA.md`.
- `docs/BETA.md` : réglages Supabase du site public repris de l'archive, nombre d'aliments Ciqual (258).
- `docs/ACCESSIBILITE.md` : réécrit d'après le code.
- `supabase/README.md` : les 3 migrations du 10/12, l'état des deux projets, une seule commande `db push`, qui nomme le projet.
- `README.md` : structure et liens à jour.
- `CLAUDE.md` : commandes, règles, erreurs et relecture inchangées ; le vocabulaire, la structure d'un écran et les pièces communes sont partis dans `ARCHITECTURE.md`, avec un résumé et un lien.
- `test/architecture_test.dart`, règle 7 : l'exception qui attendait `ARCHITECTURE.md` est retirée, avec l'accord de l'utilisateur. Seul fichier modifié hors des `.md`.

### 8. Contrôle final : fait

Version comparée : l'étiquette `avant-chantier-architecture`. Aucun changement dans `lib/` ni dans `test/` pendant cette étape, aucun défaut ajouté par le chantier.

- **Contrôles** : mise en forme, analyse, 1 068 tests, compilation web. Noms des tests comparés : aucun perdu, 3 renommés ou rangés dans un groupe. Fichiers couverts à moins de 80 % : `recipe_image` (60 %), `main.dart` (77 %), `public_profile_editor` (79 %), `taste_swipe_page` (79 %).
- **Ce qui ne devait pas bouger** : migrations, `web/`, `android/`, `ios/`, déploiement, versions des paquets, `assets/data/`, clés de stockage, adresses des pages, appels à Supabase et règles d'allergies et de régimes identiques. Seul écart visible de l'extérieur : l'adresse des deux logos.
- **Écrans sans compte**, ancienne et nouvelle version, téléphone et ordinateur : mêmes textes, mêmes positions ; aucune erreur dans la console.
- **Essai avec le compte de test**, nouvelle version, sur ordinateur : favori ajouté puis retiré, dossier créé, rempli, ouvert puis supprimé, quiz terminé (score envoyé une seule fois), allergie ajoutée puis retirée, session et données retrouvées après rechargement. Chaque envoi accepté par le serveur. Le compte est revenu à son état de départ ; un score de quiz (3 sur 3) y reste.
- **Relecture indépendante globale** : aucun défaut ajouté.

Non vérifié :

- L'abonnement à un membre : le compte de test n'a pas de pseudo, et en créer un n'était pas autorisé. Vus à l'écran : le profil d'un membre et la demande de pseudo. La suite n'est couverte que par les tests.
- Le fil d'un compte qui suit des membres ; publier, noter, commenter, signaler, supprimer un compte : tests seulement.
- Les étapes 2 à 6 de l'inscription à l'écran : tests seulement.
- Le compte connecté sur téléphone : seul le haut du profil a été regardé. Aucun essai sur un vrai téléphone, ni dans Safari ou Firefox.
- Objectif manqué : `CLAUDE.md` garde environ 1 300 mots au lieu de 1 000, par choix.

## À vérifier avant la mise en ligne

Ces points ne se voient qu'en ligne, dans les tableaux de bord :

- **Logos des e-mails.** Leur adresse sur le site change avec ce chantier : `…/assets/lib/assets/logo/EcoDiet-Logo.png` devient `…/assets/assets/logo/EcoDiet-Logo.png` (même chose pour `EcoDiet-Logo-beige.png`). Si un modèle d'e-mail Supabase affiche le logo depuis le site, corriger son adresse au moment de la publication.
- **Migrations du site public** : celle du compte officiel y est-elle appliquée ? Voir [supabase/README.md](../supabase/README.md).
- **« Mot de passe oublié »** : le lien de l'e-mail ouvre-t-il bien `/reset_password` ? Voir les réglages des e-mails dans [BETA.md](BETA.md).

## Décisions

| Date | Décision | Raison |
|---|---|---|
| 13/12/2026 | Plan validé, une étape à la fois, contexte neuf à chaque étape | Choix de l'utilisateur |
| 13/12/2026 | Ne pas intégrer la branche `dev-esteban` pour l'instant | Choix de l'utilisateur. Elle part de `main` et modifie 11 fichiers de `lib/` (calculs carbone et nutrition, inscription, connexion, fiche recette). Pour l'intégrer plus tard : reporter ses changements aux nouveaux emplacements |
| 13/12/2026 | Garder `pages/`, pas `features/` | Beaucoup d'imports touchés, aucun gain de clarté |
| 13/12/2026 | Sous-dossiers `recipe/` et `account/` dans `widgets/` | Distinguer les pièces neutres des pièces propres à EcoDiet |
| 13/12/2026 | Ne pas séparer allergies, régimes et filtres | Ils partagent le même index ; règle de sécurité |
| 13/12/2026 | Garder le cycle API ↔ favoris | Il vide les favoris à la déconnexion ; le déplacer risquerait un oubli |
| 13/12/2026 | Ne pas découper `session_api`, `app_navigation` ; ne pas ranger `scripts/` | Longs ou mêlés, mais cohérents |
| 13/12/2026 | `MyHomePage` s'appelle `MainTabsPage` | Ne plus la confondre avec `HomePage`, la page d'accueil |
| 13/12/2026 | `currentTab` (onglet affiché) dans `utils/current_tab.dart`, et non dans `app/` avec la barre de navigation | Choix de l'utilisateur. La page Profil s'en sert après une déconnexion, et une page ne doit pas dépendre de `app/` |
| 13/12/2026 | Un dossier `test/app/`, non prévu au départ | `test/` suit ainsi `lib/` : y vont les tests de la navigation, des adresses et du démarrage |
| 13/12/2026 | La liste des onglets (`AppTab`) dans `utils/current_tab.dart`, et non dans `app/` | La page Profil revient au premier onglet après une déconnexion, et une page ne doit pas dépendre de `app/` |
| 13/12/2026 | Déplacer les options de l'inscription, alors que [CLEANUP.md](archives/CLEANUP.md) notait ce partage comme voulu | Utilisées aussi par le profil et la fiche : règle « plusieurs écrans » |

## Hors chantier

Défauts trouvés pendant l'audit et le chantier, tous plus anciens que lui. À corriger dans des commits séparés, avec accord et test. Classés par importance pour les personnes qui utilisent l'app : d'abord la santé, puis les données perdues, puis les messages et les gestes, enfin ce qui ne se voit presque pas.

| Priorité | Défaut |
|---|---|
| Haute | Allergie au gluten : « pâte » au singulier, nouilles, spaghetti, couscous, boulgour et seigle ne sont pas reconnus dans les ingrédients (`_allergenWords`, `recipe_filtering.dart`) quand l'étiquette manque. Vu dans l'app : avec « Sans gluten », elle propose « Nouilles chinoises aux légumes et aux épices » |
| Haute, à décider | L'allergie et le régime du profil n'agissent que sur « Juste pour toi » et « Mes goûts ». La liste complète de l'accueil montre toutes les recettes, sans avertissement, et le filtre « Sans ces allergènes » n'est pas coché d'avance. Vu avec une allergie au gluten : « Spaetzle », « Burger maison ». Existait avant le chantier ; choix ou oubli, à trancher avec l'utilisateur |
| Moyenne | Session expirée en cours d'usage : un favori peut sembler enregistré (`_pushServerState` répond vrai). Déduit du code, non reproduit |
| Moyenne | Changement de compte pendant un envoi refusé (`_commitNow`) : favoris du premier compte sous la clé du second. Déduit du code, non reproduit |
| Moyenne | Coup de cœur perdu : quand le serveur l'a refusé, il attend dans le profil de goûts ; refaire une série de cartes avant le prochain passage à l'accueil l'efface (`saveSwipeResult`, `taste_session.dart`, ne garde que les refus de la nouvelle série). Existait avant le chantier, trouvé par la relecture de l'étape 2 |
| Moyenne | Catalogue injoignable affiché comme du vide (« Ton fil est vide ») : `catalog_api.dart` renvoie une liste vide |
| Moyenne | Score carbone : fraise, cerise, melon, pêche, abricot, framboise, panais, blettes, topinambour et d'autres n'ont aucune règle (`carbone_mapping.py`). Au-delà d'un quart de lignes inconnues, la recette n'a ni score carbone ni score santé |
| Basse | Erreur technique affichée : `session_api.dart` (4 messages), écran d'erreur de `main.dart` |
| Basse | Profil d'un membre : « S'abonner » reste actif pendant la vérification du pseudo. Un double appui envoie deux demandes ; si la page s'est rechargée entre les deux, la seconde désabonne. Deux envois reproduits, le désabonnement déduit du code |
| Basse | `social_service.dart` : déjà abonné depuis un autre appareil, « S'abonner » ne fait rien et le bouton ne change pas. Déduit du code, non reproduit |
| Basse | Profil d'un membre : page fermée pendant la vérification ou la saisie du pseudo, l'abonnement n'est pas envoyé et rien n'est dit. Existait avant le chantier ; fixé par `user_profile_controller_test` |
| Basse | Profil d'un membre : un rechargement raté ne dit rien, l'ancien profil reste affiché. De même, si le compte change pendant la lecture de son propre profil, une erreur est enregistrée sans être montrée |
| Basse | Profil d'un membre, deux chargements en même temps : la dernière réponse reçue l'emporte, même dépassée, et le bouton ou les compteurs peuvent revenir en arrière. Existait avant le chantier ; fixé par `user_profile_controller_test` |
| Basse | Fil, deux chargements en même temps (s'abonner puis se désabonner vite) : la dernière réponse reçue l'emporte, même si elle est dépassée ; et un refus reste affiché par-dessus des recettes bien lues. Existait avant le chantier ; `feed_controller_test` fixe ce comportement, à changer avec la correction |
| Basse | Se connecter depuis le fil : l'ancien fil reste ouvert derrière l'accueil (`login_page.dart` ne remplace que la page de connexion). En revenant en arrière, il affiche encore « Connecte-toi… » |
| Basse | Fil : une erreur imprévue au premier chargement (autre que `SocialException`) laisse l'attente sans fin. Peu probable, les services attrapent déjà les leurs ; fixé par `feed_controller_test` |
| Basse | Quiz : score refusé par le serveur, rien n'est dit (`quiz_controller.dart`). Fixé par `quiz_controller_test` |
| Basse | Quiz : deux appuis sur « Question suivante » avant que l'écran change sautent une question ; sur « Voir les résultats », le score part deux fois. Demande un double appui très rapide ou un appareil lent. Existait avant le chantier ; fixé par `quiz_controller_test` |
| Basse | Quiz : si la ligne du quiz est illisible mais pas ses questions, on joue et le score n'est jamais envoyé (`quiz_controller.dart`). Fixé par `quiz_controller_test` |
| Basse | Score carbone : « 1 petite boîte de maïs » compte 400 g au lieu de 140 g : « petite » est retiré avant la lecture de l'unité (`carbone_mapping.py` et `carbon_calculator.dart`) |
| Basse | Score carbone : « 2 rougets », « 2 merlans », « 2 boudins noirs » ne sont pas reconnus, alors que le singulier l'est (`carbone_mapping.py`) |
| Basse | Score carbone : « 1 citron vert » est compté comme un citron jaune ; la règle du citron vert ne sert que pour « lime » (`carbone_mapping.py`) |
| Basse | Textes trop peu contrastés et logos de l'inscription inaccessibles au clavier : liste dans [ACCESSIBILITE.md](ACCESSIBILITE.md) |
| Basse | `fixMojibake` (`recipe_text.dart`) abîme un texte juste : « CAFÉ… » devient « CAFɅ », « CAFÉ» » devient « CAFɻ » (É majuscule collé à un signe) |
| Basse | Inscription : « Verification du pseudo... » s'affiche sans accent (`account_step.dart`) |
| Basse | Profil d'un membre : la liste des abonnés ou des abonnements est relue à chaque fois que son panneau se redessine (souris sur la poignée, fenêtre redimensionnée), car la lecture est lancée dans le `builder` (`user_profile_page.dart`). Existait avant le chantier ; fixé par `user_profile_controller_test` |
| Basse | `ingredientFilterLabel` (`filter_labels.dart`) recrée ses motifs à chaque appel (vitesse non mesurée) |
| Basse | `login_page.dart` : `setState` avant le contrôle de `mounted` |
| Basse | `web/manifest.json` : `start_url: "/"` ne convient pas au site public, servi sous `/ecodiet_web/` |
| Basse | Base neuve : la migration du compte officiel s'arrête sur une erreur tant que le compte « ecodiet » n'existe pas. Rejouer toutes les migrations d'un coup, en local par exemple, échoue donc à cette étape. Déduit du code, non essayé |
| À confirmer | `web/index.html`, `robots.txt` et `sitemap.xml` désignent `ecodiet.app` : ce domaine est-il le nôtre ? |

## Journal

| Date | Étape | Résultat |
|---|---|---|
| 13/12/2026 | 0 | Point de retour, branche et ce fichier. 818 tests réussis, 5 ignorés, aucune alerte |
| 13/12/2026 | 1, session 1 | 109 tests de plus sur le quiz, le fil, le profil d'un membre, la connexion et les adresses ; `lib/` inchangé, aucun test retiré. 27 défauts introduits exprès dans une copie : tous détectés, le dernier après un test ajouté. 927 tests réussis, 5 ignorés, aucune alerte |
| 13/12/2026 | 1, session 2 | Échantillon de 366 ingrédients calculé par Python et test des 7 règles d'architecture : 12 tests de plus, `lib/` inchangé, aucun test retiré. Dans une copie, 21 violations ou exceptions inutiles introduites exprès : toutes détectées. 17 changements des règles d'ingrédients : 16 détectés, le dernier ne change aucun résultat. 19 003 lignes tirées au hasard : même résultat en Dart et en Python. Cinq défauts notés hors chantier. 939 tests réussis, 5 ignorés, aucune alerte |
| 13/12/2026 | 2 | Code déplacé tel quel (comparé ligne à ligne), exceptions 2 et 4 vides, règle 1 étendue à `app/` ; aucun test retiré, tests modifiés seulement pour leurs imports et les règles d'architecture. `main.dart` : 334 → 185 lignes ; moins couvert, car il ne garde que le démarrage, dont la partie Supabase n'est pas testable. Compilation web réussie ; connexion et lien `/reset_password` vus à l'écran, sans compte. Relecture indépendante : aucun changement de comportement, un défaut plus ancien noté hors chantier. 939 tests réussis, 5 ignorés, aucune alerte |
| 13/12/2026 | 3 | 88 fichiers Dart et les 2 logos déplacés en trois lots, prévus pour trois commits ; seuls les chemins changent, sauf `currentTab`, sorti dans son propre fichier. 21 → 17 liens entre écrans, aucune exception ajoutée, aucun test perdu (noms comparés avant et après). Dans une copie, 6 erreurs de rangement introduites exprès : toutes détectées. Compilation web réussie. Vus à l'écran, sans compte : logos de la connexion et de l'inscription (téléphone et ordinateur) et de la barre de navigation, accueil avec ses scores, `/reset_password`. Relecture indépendante : aucun changement de comportement ; elle a fait compléter cette ligne. 941 tests réussis, 5 ignorés, aucune alerte |
| 13/12/2026 | 4 | 9 fichiers de `lib/` et un test déplacés, `account_choices` sorti de `onboarding_widgets`. Hors imports, les lignes de `lib/` sont exactement les mêmes avant et après. 17 → 5 liens entre écrans, aucune exception ajoutée, règle 10 en plus ; aucun test perdu (noms comparés avant et après). Dans une copie, 4 erreurs de rangement introduites exprès : toutes détectées. Compilation web réussie. Vus à l'écran, sans compte : connexion et accueil (cartes, badges carbone, santé et saison) ; inscription, profil et fiche non ouverts, couverts par les tests. Relecture indépendante : aucun changement de comportement ; elle a fait corriger un commentaire et les mesures. 942 tests réussis, 5 ignorés, aucune alerte |
| 13/12/2026 | 5, session 1 | Le fil a son contrôleur (couvert à 100 %) ; `feed_page.dart` : 473 → 436 lignes, plus aucun appel à l'API. 34 tests de plus, aucun retiré ni modifié, règle 11 en plus. Dans une copie, 36 défauts introduits exprès : tous détectés, après des tests corrigés, ajoutés ou élargis pour 12 d'entre eux. Compilation web réussie. Vu à l'écran, sans compte : le fil et son invitation à se connecter ; le fil d'un compte connecté n'est couvert que par les tests. Relecture indépendante : ancienne et nouvelle page comparées sur 400 scénarios au hasard, aucun changement de comportement ; elle a fait ajouter des tests, élargir la règle 11 à tout le dossier de l'écran et noter trois défauts plus anciens hors chantier. 976 tests réussis, 5 ignorés, aucune alerte |
| 13/12/2026 | 5, session 2 | Le profil d'un membre a son contrôleur (page et contrôleur couverts à 100 %) ; `user_profile_page.dart` : 622 → 547 lignes, plus aucun appel direct aux données. 50 tests de plus, aucun retiré ni modifié, hors la liste de la règle 11. Dans une copie, 55 défauts introduits exprès : tous détectés, dont un après un test ajouté, sauf un sans effet (la page a une double protection). Compilation web réussie. Vu à l'écran, sans compte : le message « Connecte-toi pour voir les profils. » ; le profil affiché à un compte connecté n'est couvert que par les tests. Relecture indépendante : ancienne et nouvelle page comparées sur 5 000 scénarios au hasard, aucun changement visible. Seul écart : page fermée pendant la vérification du pseudo, une erreur technique ne part plus dans la console ; l'abonnement n'est toujours pas envoyé. Elle a fait préciser un commentaire et noter des défauts plus anciens hors chantier. 1 026 tests réussis, 5 ignorés, aucune alerte |
| 13/12/2026 | 5, session 3 | Le quiz a son contrôleur (couvert à 100 % ; la page à 99,6 %, comme avant : une couleur impossible à atteindre) ; `quiz_page.dart` : 716 → 620 lignes, plus aucun appel direct aux données. 31 tests de plus, aucun retiré ni modifié, hors la liste de la règle 11. Dans une copie, 57 défauts introduits exprès : tous détectés, dont un après un test complété. Compilation web réussie. Vu à l'écran, sans compte : une partie entière, les résultats, « Recommencer » et la demande avant de quitter ; l'envoi du score n'est couvert que par les tests. Relecture indépendante : ancienne et nouvelle page comparées sur 390 parties au hasard, aucun changement de comportement ; elle a fait compléter un test et noter un défaut plus ancien hors chantier. 1 057 tests réussis, 5 ignorés, aucune alerte |
| 13/12/2026 | 6 | Les cinq lots sont faits. Libellés : 266 lignes déplacées à l'identique, et `recipe_filtering.dart` ne change que par ses imports. 11 tests de plus, écrits et passés d'abord sur l'ancien code ; aucun perdu, les autres modifiés seulement pour leurs imports et pour des noms (`appTabs` → `AppTab.values`). Dans une copie, 22 défauts introduits exprès : tous détectés. Compilation web réussie. Vus à l'écran, sans compte : les onglets (ordinateur et téléphone), le logo, les filtres et une fiche ; fil rempli, dossiers et déconnexion couverts par les tests seulement. Relecture indépendante : aucun défaut, aucun changement de comportement. 1 068 tests réussis, 5 ignorés, aucune alerte |
| 13/12/2026 | 6, code sans effet | Retiré avec accord : deux arguments jamais lus et trois éléments des recommandations jamais affichés. Sept fichiers de tests adaptés, aucun test supprimé. Pas de nouvelle relecture indépendante ni de nouveau contrôle à l'écran : rien de ce code n'était affiché. 1 068 tests réussis, 5 ignorés, aucune alerte |
| 13/12/2026 | 7 | Documents écrits ou corrigés d'après le code. Chaque règle de l'ancien `CLAUDE.md` retrouvée dans le nouveau ou dans `ARCHITECTURE.md` ; liens et chemins contrôlés par un script à part et par la règle 7. Aucune opération distante : ce qui ne se voit qu'en ligne est marqué « à vérifier ». Trois petits défauts notés hors chantier. 1 068 tests réussis, 5 ignorés, aucune alerte |
| 13/12/2026 | 8 | Contrôle final : ancienne et nouvelle version comparées (code, tests, écrans sans compte), essai réel avec le compte de test, relecture indépendante globale. Aucun défaut ajouté par le chantier, donc aucune correction ; `lib/` et `test/` inchangés. Défauts hors chantier classés par importance, un ajouté (l'allergie du profil n'agit pas sur la liste complète). Non vérifié : voir l'étape 8. 1 068 tests réussis, 5 ignorés, aucune alerte |

## Fonctions

Le but : un réseau social de la cuisine, où chaque recette reçoit automatiquement des scores (carbone, saison, santé, et adéquation à l'objectif de chacun).

| # | Étape | Contenu | État |
|---|---|---|---|
| 1 | Publier une recette | Photo, ingrédients avec quantités, étapes ; scores carbone et saison calculés à la création | **fait** |
| 2 | Profils et abonnements | Pseudo et bio, page publique de chaque utilisateur avec ses recettes, bouton « S'abonner », « par @pseudo » sur les recettes | **fait** |
| 3 | Score santé et portions | Note A à E, vitamines et minéraux, nombre de portions : voir « Score santé » | **fait** |
| 4 | Notes et commentaires | Note de 1 à 5 étoiles (privée ; moyenne publique sur la fiche et les cartes ; pas sur sa propre recette), commentaires signés du pseudo. On supprime ses commentaires et ceux de ses recettes ; un commentaire signalé trois fois est masqué (voir « Modérer les commentaires » dans [BETA.md](BETA.md)) | **fait** |
| 5 | Score « adapté à mon objectif » | Calculé à l'affichage, pour la personne qui regarde (`lib/rules/goal_fit.dart`), à partir de son objectif (choisi à l'inscription ou dans Profil > Mon objectif) : calories et protéines pour 100 g et par portion, fibres, score santé, ou impact carbone et saison pour l'objectif carbone. Verdict « très / moyennement / peu adaptée » avec ses raisons sur la fiche, pastille « Pour toi » sur les cartes. Une indication, pas un conseil médical | **fait** |
| 6 | Fil et recherche | Onglet « Fil » : les recettes des comptes suivis, de la plus récente à la plus ancienne ; tant qu'il est vide, les dernières recettes des autres membres pour trouver qui suivre. Recherche : filtres « Scores » (impact carbone, score santé, très adaptées à mon objectif) et « Communauté » (note minimale, recettes des membres uniquement), tris par score santé, note, objectif et date | **fait** |
| 7 | Reels | Vidéos courtes du résultat, avec un lien vers la recette et le profil. Demande d'abord de choisir un hébergement vidéo : le plan gratuit de Supabase (1 Go de stockage, 5 Go de trafic par mois) ne tient que quelques dizaines de vidéos | à faire |

### Score santé

- **Source** : table **Ciqual 2025** de l'ANSES (licence Etalab 2.0). Extrait de 258 aliments dans `scripts/ciqual2025_extrait.json` ; `scripts/nutrition_mapping.py` en tire les données de l'app, `assets/data/nutrition.json`. Pourquoi pas Open Food Facts : il décrit surtout des produits emballés (code-barres), alors que les recettes utilisent des ingrédients de base (tomate, farine, poulet).
- **Note** : méthode du **Nutri-Score** 2023, sous le nom « Score santé » (le logo officiel est une marque de Santé publique France). Pastille sur les cartes, détail pour 100 g et par portion sur la fiche, score en direct dans le formulaire ; nombre de portions demandé à la publication.
- **Vitamines et minéraux** (19, `lib/rules/micronutrients.dart`) : comparés aux valeurs nutritionnelles de référence européennes (VNR) ; repères « riche en » (30 % de la VNR pour 100 g) et « source de » (15 %) sur la fiche, détail par portion en dépliant. Ils ne changent pas le score santé.
- **Valeur absente de Ciqual** : prise chez un aliment proche (liste `COMPLEMENTS` de `scripts/nutrition_mapping.py`, par exemple tomme de Savoie pour une tomme de vache) ; les vitamines B12 et D comptent 0 pour les végétaux. Sinon elle compte 0, et l'apport n'est affiché que si 90 % de la masse des ingrédients est connue.
- **Catalogue, au 10 décembre 2026** : les 301 recettes ont une note ; 260 ont les 19 vitamines et minéraux, toutes en ont au moins 11.
