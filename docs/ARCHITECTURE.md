# Architecture

Où se trouve chaque chose, où ranger un nouveau fichier et quels mots employer. À lire avant de créer, déplacer ou renommer du code. Les règles de travail (Git, Supabase, erreurs, relecture) sont dans [CLAUDE.md](../CLAUDE.md).

## Les écrans

Un écran = un dossier de `lib/pages/`, page comprise. Les tests sont dans `test/pages/`.

| Écran | Adresse | Dossier | Contrôleur | Tests |
|---|---|---|---|---|
| Connexion | `/login` | `login/` | aucun | `login_page_test` |
| Nouveau mot de passe (lien reçu par e-mail) | `/reset_password` | `login/` | aucun | `password_reset_screens_test` |
| Inscription | `/create_account` | `create_account/` | `create_account_controller` | `create_account_controller_test`, `create_account_page_test`, `password_strength_test` |
| Accueil | `/home`, onglet 1 | `home/` | `home_controller` | `home_controller_test`, `home_page_test`, `home_cards_test`, `filter_panel_test` |
| « Voir tout » | aucune, ouvert par l'accueil | `home/` (`all_recipes_page`) | aucun, reçoit sa liste | `home_controller_test` et `home_page_test` |
| Fil | `/home`, onglet 2 | `feed/` | `feed_controller` | `feed_controller_test`, `feed_page_test`, `feed_post_test` |
| Favoris | `/home`, onglet 3 | `folder/` | `folder_controller` | `folder_controller_test` |
| Dossier | `/folder` | `folder/`, même page que les favoris | `folder_controller` | `folder_controller_test` |
| Profil | `/home`, onglet 4, ou `/profile` | `profile/` | `profile_controller` | `profile_controller_test`, `profile_page_test` |
| Profil d'un membre | `/user` | `user_profile/` | `user_profile_controller` | `user_profile_controller_test`, `user_profile_page_test` |
| Fiche recette | `/recipe` | `recipe_infos/` | `recipe_infos_controller`, `reviews_controller` (avis) | `recipe_infos_controller_test`, `reviews_controller_test`, `recipe_infos_page_test`, `recipe_infos_account_test`, `score_card_test` |
| Publier une recette | `/publish` | `publish_recipe/` | `publish_recipe_controller` | `publish_recipe_controller_test`, `publish_recipe_page_test` |
| Quiz | `/quiz` | `quiz/` | `quiz_controller` | `quiz_controller_test`, `quiz_page_test` |
| Goûts (cartes à swiper) | `/taste` | `taste/` | aucun ; chargement et votes dans `lib/services/taste_session.dart` | `taste_swipe_deck_test` ; dans `test/services/` : `save_swipe_result_test`, `preferences_reading_test` |

- Les adresses sont dans `lib/app/app_routes.dart`, sauf `/reset_password`, lue par `lib/main.dart`. **Ne pas les changer** : les e-mails utilisent `/reset_password`.
- Seules `/login`, `/create_account`, `/home`, `/profile`, `/taste` et `/reset_password` s'ouvrent depuis la barre du navigateur. Les autres renvoient à l'accueil ou à la connexion : elles attendent des informations de la page précédente.
- Les onglets (ordre, noms, icônes) sont dans `AppTab`, `lib/utils/current_tab.dart` ; leurs pages, dans `lib/app/main_tabs_page.dart` ; la barre de navigation, dans `lib/app/app_navigation.dart`. Tests : `test/app/`.

## Les dossiers de `lib/`

| Dossier | Contenu |
|---|---|
| `main.dart` | Démarrage, réglages Supabase, écran d'erreur |
| `app/` | Adresses, thème, onglets, barre de navigation |
| `pages/` | Les écrans |
| `widgets/` | Pièces communes `App…`, qui ne connaissent ni données ni compte ; `recipe/` (carte et photo de recette, badges, ouverture d'une fiche ou de la publication) ; `account/` (avatar, choix du compte, objectif, profil public, dossiers, ouverture du profil d'un membre ou de la connexion) |
| `services/` | Accès aux données : `EcoDietApi()` et ses domaines dans `api/`, Supabase, favoris, avis, abonnements, publication, photos |
| `rules/` | Calculs et règles, sans réseau : allergies, régimes, filtres, goûts, scores |
| `models/` | Descriptions des données |
| `utils/` | Couleurs, styles, textes affichés, dates, journal, onglet affiché |

### Qui peut utiliser qui

`main → app → pages → widgets → services → rules ↔ models → utils`

On peut sauter un niveau vers la droite, jamais revenir vers la gauche. `rules` et `models` se connaissent : une recette affichée porte ses scores.

`test/architecture_test.dart` contrôle ces règles à chaque lancement des tests :

1. `services/`, `rules/`, `models/`, `utils/` et `widgets/` n'utilisent ni page ni `app/` ; une page n'utilise pas `app/`.
2. Un modèle n'utilise pas `EcoDietApi`.
3. Supabase n'est utilisé que dans `services/` et `main.dart`.
4. Un contrôleur n'utilise pas de page.
5. Aucun cycle entre fichiers, sauf l'API et les favoris (voir « Décisions »).
6. Cinq liens admis entre dossiers d'écrans, pas un de plus : l'inscription, l'accueil et le profil ouvrent les goûts ; le profil vide le cache de l'accueil.
7. Les liens et les chemins cités dans la documentation existent (hors archives).
8. Toute page est dans le dossier de son écran.
9. `rules/` n'utilise ni service, ni page, ni pièce.
10. Dans `widgets/`, seuls `goal_picker` et `public_profile_editor` accèdent aux données. Ne pas en ajouter.
11. Le fil, le quiz et le profil d'un membre lisent leurs données par leur contrôleur seulement.

Une règle qui échoue se corrige dans le code ou le texte. Les listes d'exceptions ne s'allongent pas sans l'accord de l'utilisateur.

## Où ranger un nouveau fichier

| Nouveau code | Sa place |
|---|---|
| Écran | `lib/pages/<nom>/`, et son adresse dans `lib/app/app_routes.dart` |
| Morceau d'un seul écran | Le dossier de cet écran |
| Pièce utilisée par plusieurs écrans | `lib/widgets/` si elle est neutre, sinon `recipe/` ou `account/` |
| Calcul ou règle, sans réseau | `lib/rules/` |
| Lecture ou envoi de données | `lib/services/` ; par domaine dans `lib/services/api/` |
| Forme d'une donnée | `lib/models/` |
| Couleur, taille de texte, arrondi, espace | `lib/utils/app_colors.dart`, `lib/utils/app_style.dart` |
| Libellé ou message affiché à plusieurs endroits | `lib/utils/text_labels.dart` |
| Onglet | `AppTab`, puis sa page dans `lib/app/main_tabs_page.dart` |
| Changement de la base | Une nouvelle migration : [supabase/README.md](../supabase/README.md) |
| Test | Le même dossier que le code, sous `test/` ; tous les écrans ensemble dans `test/pages/` ; fausses API et aides dans `test/helpers/` |

### Structure d'un écran

Modèle à suivre : `lib/pages/folder/`.

- `lib/pages/<nom>/<nom>_page.dart` : assemble la page, écoute le contrôleur, gère navigation et messages. Pas d'appel à `EcoDietApi`.
- `lib/pages/<nom>/<nom>_controller.dart` : état et logique, dans un `ChangeNotifier` sans widget ni `BuildContext`. `EcoDietApi` est injectable (`EcoDietApi? api`) pour les tests.
- `lib/pages/<nom>/<nom>_widgets.dart` : affichage seul ; données et actions reçues en paramètres. Un gros bloc a son propre fichier.
- Chaque contrôleur a son test : `test/pages/<nom>_controller_test.dart`.
- Viser moins de 400 lignes par fichier. Une petite page sans logique n'a pas besoin de contrôleur.

**Pas encore à ce modèle** : la connexion, les goûts, et dans le profil « Mes recettes » et le profil public appellent encore les données sans contrôleur ; l'accueil s'en sert seulement pour savoir si l'on peut publier. À reprendre avec l'accord de l'utilisateur, dans un commit à part.

## Vocabulaire : une idée, un mot

Noms de classes, fonctions, variables et fichiers en **anglais**. Restent en français : les textes affichés, les commentaires, les colonnes et fonctions Supabase (`titre`, `publier_recette`), les clés JSON et les clés de stockage. La traduction se fait à un seul endroit, à la lecture ou à l'envoi des données (`fromMap`, `fromRow`, `params`).

| Idée | Mot du code | À ne plus introduire |
|---|---|---|
| recette | `recipe` ; `RecipePreview` (vignette), `RecipeDetails` (fiche complète) | `recette` |
| dossier, favori | `folder`, `favorite` | |
| régime | `diet` | `regime` |
| allergène | `allergen` | `allergene` |
| allergies et régime à respecter | `DietConstraints` | `SwipeConstraints` |
| auteur | `author` | `auteur` |
| recette publiée par un membre | `byMember` | `isUserRecipe` |
| étape | `step` | `etape`, `instruction` |
| durée | `duration` (`durationMinutes`) | `duree`, `dureeMinute`, `temps` |
| titre | `title` | `titre` |
| ustensile | `utensil` | `equipement`, `equipment` |
| type de plat | `dishType` | `typePlat` |
| objectif | `goal` | `objectif` |
| goûts | `taste` | |
| avis (note et commentaire) | `review` ; `rating`, `ratingCount` (note), `comment`, `commentCount` (commentaire) | `note` (au sens de `rating`), `commentaire` |
| libellé | `label` | `libelle` |
| date de publication | `createdAt` | `creeLe` |
| compte officiel | `official` | `officiel` |
| feuille de secours (photo absente) | `leaf` | |
| santé, carbone | `health`, `carbon` | `sante`, `carbone` |
| pertinence | `relevance` | `pertinence` |
| saison | `season` | `saison` |
| nom, prénom | `lastName`, `firstName` | `nom`, `prenom` |
| pseudo, portions, occasion | `pseudo`, `portions`, `occasion` | `username`, `servings` |
| photo | `photo` (fichier ou chemin), `imageUrl` (adresse prête à afficher) | |

Exceptions :

- les constantes de `Micronutrient` (`vitamineC`, `cuivre`…) sont aussi les clés lues dans `assets/data/` : ne pas les traduire ;
- `RecipeDisplayModel.category` est le type de plat, et `RecipeFilters.diets` mélange régimes et types de plat (`isDietLabel` les sépare) : noms anciens, à revoir un jour.

Idée absente du tableau : chercher d'abord le mot déjà employé dans `lib/`, puis l'ajouter ici.

## Pièces communes et style « Doux »

Réglages : `lib/utils/app_style.dart` (`AppTextStyles`, `AppRadius`, `AppBorders`, `AppSpacing`, `AppSizes`, `AppShadows`) et `lib/utils/app_colors.dart`. Tests : `test/widgets/`, dont `common_widgets_test.dart` pour les pièces `App…`.

| Besoin | Pièce de `lib/widgets/` |
|---|---|
| Bouton | `AppButton` (`primary`, `secondary`, `quiet`, `danger`, `onDark`), `AppIconButton`, `AppBackButton` (« Retour ») |
| Carte, liste dans une carte | `AppCard`, `AppListCard` et `AppListRow` |
| Titre d'une partie | `SectionTitle` |
| Pastille | `AppPill` (verte, `strong`, `neutral`, `orange`, `red`) |
| Choix à cocher, choix en cours | `ToggleChip`, `RemovableChip` |
| Champ | `AppTextField`, `AppSearchField` (et `SuggestionList`), `AppMessageField` (texte à publier) ; `appFieldDecoration` pour un champ dans une ligne de formulaire ; `PasswordField` (mot de passe) |
| Cartes qui défilent | `CardCarousel` |
| Menu « … », fenêtre, panneau du bas, message bref | `AppMenuButton`, `AppDialog`, `showAppSheet`, `showAppMessage` |
| Demande avant de supprimer | `confirmDelete` |
| Page vide ; refus dans un formulaire | `AppEmptyState` ; `AppErrorBox` |
| Photo | `CoverNetworkImage` ; pour une recette, `RecipePhoto` (avec la feuille de secours) |
| Recette | `RecipeCard`, `RecipeFacts` (temps, difficulté), `RecipeItemList` (ingrédients, étapes), `DurationBadge`, `CarbonBadge`, `HealthBadge`, `SeasonBadge`, `GoalFitPill` |
| Ouvrir une page | `openRecipe` (fiche), `openUserProfile` (membre), `openPublish` (publication, pseudo demandé avant), `openLoginAfterLogout` (connexion, sans rien derrière) |

- Style choisi le 12/12/2026 ; pages faites : profil, accueil, « Voir tout », fiche recette, dossiers et favoris, quiz, fil, profil d'un membre, goûts, publication, connexion, inscription.
- Une page refaite ou nouvelle prend ces pièces et ces réglages, jamais de taille de texte, de couleur ni d'arrondi écrits à la main. Il manque une pièce : la créer dans `lib/widgets/`, avec son test.
- Une seule version d'une pièce pour téléphone et ordinateur ; elle s'adapte à la largeur reçue (`LayoutBuilder`).
- Les pages pas encore refaites gardent leur style : ne pas les convertir au passage, ni toucher au thème (`lib/app/app_theme.dart`), sans accord.

## Décisions à garder en tête

| Décision | Raison |
|---|---|
| Allergies, régimes et filtres restent ensemble (`lib/rules/recipe_filtering.dart`) | Ils partagent le même index ; règle de sécurité |
| L'API et les favoris s'utilisent l'un l'autre | L'API vide les favoris à la déconnexion ; déplacer ce code risquerait un oubli |
| `pages/`, et non `features/` | Beaucoup de fichiers touchés, aucun gain de clarté |
| `session_api.dart` et `app_navigation.dart` restent longs | Cohérents ; les couper n'aiderait pas |
| L'onglet affiché est dans `utils/`, et non dans `app/` | Le profil s'en sert, et une page n'utilise pas `app/` |
| Pas de fichier de réglages Vercel dans le dépôt | Tout autre projet Vercel relié au dépôt le lirait aussi ; les réglages sont dans [BETA.md](BETA.md) |
| `android/` et `ios/` sont gardés | Pour une future application mobile |

Le détail et les dates des décisions du chantier d'architecture sont dans [CHANTIER_ARCHITECTURE.md](archives/CHANTIER_ARCHITECTURE.md) ; les décisions qui ne touchent pas au code, dans [ROADMAP.md](ROADMAP.md#décisions).
