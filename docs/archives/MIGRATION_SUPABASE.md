# Plan de migration vers Supabase

Rédigé le 9 décembre 2026, à partir du code de ce dépôt, puis mis à jour le même jour avec les décisions ci-dessous.

## Objectif

Quitter Google Cloud (bridge Cloud Run, BigQuery, bucket des photos) pour Supabase : d'abord l'offre hébergée gratuite, plus tard un serveur autohébergé. Le rôle futur de BigQuery et de Dataiku (préparation des recettes, analyses) se décide en phase 0.

| | Aujourd'hui | Après |
|---|---|---|
| Site | GitHub Pages | GitHub Pages (inchangé) |
| Recettes | BigQuery, lues via le bridge Cloud Run (`?table=`) | Supabase, source unique. Si Dataiku produit encore des recettes, synchronisation hebdomadaire en attendant (phase 2) |
| Photos | Bucket Google de Dataiku (dossier `staging`) | Bucket `recettes` de Supabase Storage |
| Comptes | `dim_utilisateur` téléchargée dans le navigateur (faille) | Supabase Auth |
| Favoris, dossiers, préférences | Surtout dans le navigateur (perdus en changeant d'appareil) | Tables Supabase, protégées par RLS |
| Swipes | Copie locale, routes du bridge pas encore créées | Table `user_swipe` |
| Quiz | Méthodes vides | Tables `quiz`, `quiz_question`, `quiz_option`, `user_quiz_score` |
| Serveurs à maintenir | Bridge (et `server/auth` s'il est déployé) | Aucun, puis le serveur autohébergé (phase 9) |

## Décisions (9 décembre 2026)

- **Supabase hébergé, offre gratuite, pour commencer** : un projet de test et un projet de production, région Paris.
  - **Révisé le 9 décembre 2026 : un seul projet pour l'instant.** Le projet de test (`pugsudoddjlmiyzjdcxq`, Irlande) servira aussi au site public. Avant la bascule, il faudra le vider de ses données d'essai (quiz de démonstration, comptes de test). Un projet séparé à Paris reste possible plus tard : les migrations et le script d'import permettent de le remplir à l'identique.
- **Autohébergement plus tard**, comme porte de sortie. C'est le même logiciel : la bascule se prépare dès maintenant (phase 9) et ne demandera pas de changer le code de l'app.
- **Toute la base est décrite dans `supabase/migrations/`** (voir [supabase/README.md](../../supabase/README.md)). Aucune modification par clics dans le tableau de bord ; les réglages qui ne sont pas du SQL se notent dans la section « Réglages faits dans le tableau de bord ».
- **Les photos quittent Google** pour Supabase Storage, compressées en WebP pour économiser le trafic (5 Go par mois sur l'offre gratuite).
- **Les anciens comptes sont abandonnés.** Les 8 comptes de `dim_utilisateur` ne sont pas importés : chacun recrée son compte dans Supabase. Leurs favoris et dossiers, qui n'existent que dans leur navigateur, ne suivent pas. Pas de script d'import, pas de clé `service_role` à manipuler, pas d'envoi d'e-mails en masse.
- **Le site reste sur GitHub Pages.** Cloudflare Pages (trafic illimité, adresse de test par pull request) reste une option, indépendante de cette migration.

## Principe : migrer sans casser la production

1. **On garde l'interface publique d'`EcoDietApi`.** Les pages et contrôleurs appellent une quarantaine de méthodes (`login`, `getAllRecettesPreview`, `addToFavorites`…). Les tests utilisent déjà des faux (`_FakeApi implements EcoDietApi`) dans `home_controller_test.dart`, `folder_controller_test.dart` et `profile_controller_test.dart`. Si cette interface ne change pas, les pages, les contrôleurs et leurs tests restent intacts.
2. **Deux implémentations coexistent pendant la transition.** Le code actuel devient `BridgeEcoDietApi`, le nouveau `SupabaseEcoDietApi`. La variable `DATA_PROVIDER`, déjà présente dans les fichiers `env`, choisit l'une ou l'autre au démarrage.
3. **Revenir en arrière** revient à remettre `DATA_PROVIDER=gcp_bridge` et à redéployer.

## Vue d'ensemble

| Phase | Contenu | Effort | Dépend de |
|---|---|---|---|
| 0 | Préparer : inventaire, décisions | Faible | — |
| 1 | Créer et sécuriser la base Supabase | Faible | 0 |
| 2 | Charger et synchroniser les recettes | Moyen | 1 |
| 3 | Comptes et e-mails | Moyen | 1 |
| 4 | Réécrire la couche de données de l'app | **Élevé** (l'essentiel du travail) | 1, 2, 3 |
| 5 | Contenu des quiz | Moyen | 1 (en parallèle de 4) |
| 6 | Bascule | Faible | 4 |
| 7 | Nettoyer et fermer l'ancien système | Faible | 6 |
| 8 | Bonus : recettes similaires | Moyen | 2 |
| 9 | Plus tard : passer en autohébergé | Moyen | 6 |

---

## Phase 0 : préparer

- [ ] **Retrouver le code du bridge.** Le service Cloud Run `recuperer-donnees-site` n'est pas dans ce dépôt. Le chercher dans la console Google Cloud ou auprès de l'équipe, pour savoir exactement ce qu'il fait (routes, écritures dans BigQuery).
- [ ] **Lister ce qui lit BigQuery en dehors de l'app.** Dataiku, des tableaux de bord ou des analyses utilisent-ils `dim_utilisateur` ou les favoris ? Si oui, il faudra prévoir un export de Supabase vers BigQuery (phase 7).
- [x] **Compter les comptes existants** : **8 comptes** (voir l'inventaire ci-dessous). Les inviter un par un à choisir un nouveau mot de passe est simple (phase 3).
- [ ] **Décider si Supabase devient la seule source des recettes.** Le catalogue n'a pas bougé dans BigQuery depuis le 20 mai 2026 : le pipeline Dataiku ne semble plus tourner. Si c'est confirmé, pas de synchronisation hebdomadaire.
- [ ] **Décider si l'on garde les mesures demandées à l'inscription** (genre, date de naissance, taille, poids, poids visé). L'app les collecte mais ne s'en sert nulle part ensuite. Les migrations les conservent pour ne rien perdre ; les supprimer du formulaire réduirait les données sensibles stockées.
- [ ] **Choisir un service d'envoi d'e-mails** (voir phase 3). Resend est déjà prévu dans `server/auth` ; Brevo est une autre option avec offre gratuite.
- [x] **Créer une branche** `migration-supabase`.
- [x] **Écrire les migrations** dans `supabase/migrations/` (à appliquer en phase 1).
- [ ] **Installer les outils** sur le Mac : CLI Supabase, `psql` (paquet `libpq`), Google Cloud SDK (`gcloud` et `bq`).
- [ ] **Se connecter** : `supabase login` et `gcloud auth login`, lancés par toi dans un terminal. Aucun mot de passe ni clé dans la conversation ou dans le dépôt.

### Inventaire de BigQuery (9 décembre 2026)

Projet `hazel-logic-476722-u9`, dataset `dataiku`, tables préfixées `node_7e227912_ECODIETYNOV_`. Le compte Google du projet EcoDiet a accès **au dataset seulement** (partage), pas au reste du projet : impossible de voir le service Cloud Run du bridge, qui est dans le projet n° 799180662783.

**Tables à migrer.** Leurs colonnes sont identiques à celles de `supabase/migrations/` ; seuls deux noms changent.

| BigQuery | Postgres | Lignes | Modifiée le |
|---|---|---|---|
| `dim_allergene` | `dim_allergene` | 13 | 20 mai 2026 |
| `dim_equipement` | `dim_equipement` | 77 | 20 mai 2026 |
| `dim_ingredients` | `dim_ingredient` | 1 741 | 14 janv. 2026 |
| `dim_occasion` | `dim_occasion` | 9 | 20 mai 2026 |
| `dim_regime` | `dim_regime` | 4 | 20 mai 2026 |
| `dim_temps_bin` | `dim_temps_bin` | 13 | 20 mai 2026 |
| `dim_type_plat` | `dim_type_plat` | 6 | 20 mai 2026 |
| `fact_recette_base` | `fact_recette_base` | 300 | 20 mai 2026 |
| `fact_ingredients_recette` | `fact_ingredients_recette` | 2 912 | 20 mai 2026 |
| `fact_recette_allergene` | `fact_recette_allergene` | 262 | 20 mai 2026 |
| `fact_recette_equipements` | `fact_recette_equipement` | 1 735 | 20 mai 2026 |
| `fact_recette_occasion` | `fact_recette_occasion` | 300 | 20 mai 2026 |
| `fact_recette_regime` | `fact_recette_regime` | 300 | 20 mai 2026 |
| `fact_recette_type_plat` | `fact_recette_type_plat` | 268 | 20 mai 2026 |

**Comptes.** `dim_utilisateur` : 8 lignes, modifiée le 9 décembre 2026. En plus des champs prévus, elle contient `genre`, `date_naissance`, `taille_cm`, `poids_kg` et `poids_cible_kg`, que le formulaire d'inscription envoie : la migration `20261209120100_profil_utilisateur.sql` les reprend. On ne migre ni `user_id` ni `mdp` (empreinte du mot de passe).

**À éclaircir avec le code du bridge :**

- `recettes_tinder` (431 lignes, colonnes `user_id` et `id_recette`) : l'app n'y fait jamais référence. Elle est sans doute écrite par le bridge, peut-être lors des swipes.
- L'app envoie les favoris au bridge (`/favorites`), mais aucune table de favoris n'existe dans le dataset. Ils ne sont peut-être enregistrés nulle part côté serveur.
- `dossiers` (1 ligne, sans colonne propriétaire) et `dossier_recettes` (vide) : l'app ne les utilise pas. Rien à migrer.

**Tables à ne pas migrer** : étapes intermédiaires du pipeline Dataiku (`classifier_*`, `recettes`, `recettes_classified`, `stg_recettes`, `prepare_marmiton_raw`, `recette_texte`, `test`, `dim_temps`) et tables des autres projets (`TESTGC_*`, `CONTROLES_DEMO_*`).

**Si la migration doit durer plus de quelques jours**, la faille de connexion reste ouverte pendant tout ce temps. Dans ce cas, déployer d'abord `server/auth` (prêt et testé), quitte à l'abandonner après la bascule.

## Phase 1 : créer et sécuriser la base

- [x] **Projet de test créé** : `pugsudoddjlmiyzjdcxq`, région `eu-west-1` (Irlande, dans l'UE), relié au dépôt avec `supabase link`.
- [ ] **Projet de production** (en attente : un seul projet pour l'instant, voir les décisions), à créer une fois le test validé (l'offre gratuite autorise deux projets actifs). Choisir une région précise dans l'UE, de préférence **West EU (Paris), `eu-west-3`**, plutôt que la région générale « Europe », qui peut placer les données hors de l'UE. Les allergies d'un utilisateur peuvent être considérées comme des données de santé.
- [x] **Appliquer les migrations** de `supabase/migrations/` sur le projet de test (fait le 9 décembre 2026), avec la CLI : `supabase link`, puis `supabase db push` (voir [supabase/README.md](../../supabase/README.md)). Elles contiennent :
  - le schéma de référence (tables, index, 25 règles RLS), repris de `database/supabase_schema.sql` sans ses données de démonstration ;
  - des droits réduits au strict nécessaire : un visiteur ne peut que lire le catalogue et les quiz, même si une règle RLS était mal écrite ;
  - le profil utilisateur (pseudo, objectif, régime, allergies, et les mesures demandées à l'inscription : genre, date de naissance, taille, poids), avec la création automatique de la ligne `utilisateurs` à l'inscription. Les allergies sont acceptées en liste ou en chaîne séparée par des virgules, le format qu'envoie aujourd'hui `create_account_page.dart` ;
  - la fonction `pseudo_disponible()`, qui répond oui ou non sans exposer la table `utilisateurs` aux visiteurs ;
  - la table `user_swipe` et la vue `v_user_swipe_courant` ;
  - la vue du catalogue `v_recette_preview`, avec les mêmes champs que `/catalog/previews` de `server/auth` : l'app pourra réutiliser la lecture de `_fetchCatalog()` et charger tout le catalogue en une requête ;
  - le bucket public `recettes` pour les photos ;
  - le retrait du droit d'appeler `handle_new_user()` par l'API, demandé par le conseiller de sécurité.

  Ne pas utiliser `database/supabase_missing_tables.sql`, plus ancien et incohérent (il crée `user_favoris` au lieu de `user_favorite`).
- [x] **Contrôler la sécurité avec la clé publique**, comme le ferait un inconnu (fait le 9 décembre 2026, à refaire après chaque nouvelle migration et sur la production) :
  - lire le catalogue (`v_recette_preview`, `dim_*`) : autorisé ;
  - lire `utilisateurs`, `user_favorite`, `user_swipe` : refusé (HTTP 401) ;
  - ajouter une recette ou un allergène : refusé (HTTP 401) ;
  - appeler `pseudo_disponible()` : autorisé, répond oui ou non ;
  - appeler `handle_new_user()` : introuvable par l'API ;
  - conseiller de sécurité (`supabase db advisors --remote --type security`) : aucune table sans RLS. Restent deux avertissements acceptés : `pseudo_disponible()` (appelable par les visiteurs, c'est voulu) et `rls_auto_enable()` (créée par Supabase pour l'option « RLS automatique »). Depuis l'arrivée des comptes, un troisième : la protection contre les mots de passe divulgués (vérification auprès de HaveIBeenPwned) est désactivée. Elle se règle dans Authentication ; d'après la documentation de Supabase, c'est une option des offres payantes. À réexaminer avant la production.

## Phase 2 : charger et synchroniser les recettes

- [x] **Importer le catalogue depuis BigQuery** dans le projet de test (fait le 9 décembre 2026). Script (retiré le 11 décembre 2026, dans l'historique Git) : [scripts/export_catalogue_bigquery.py](https://github.com/EcoDiet/ecodiet_web/blob/65428727998c592f0c36a94f65db84b5172ac4a9/scripts/export_catalogue_bigquery.py).
  1. `python3 scripts/export_catalogue_bigquery.py --out <fichier hors du dépôt>.sql` lit les 14 tables avec `bq head` (aucune requête facturée), vérifie les doublons, les valeurs obligatoires et les liens, puis écrit le fichier SQL. Il s'arrête si un lien pointe vers une ligne absente.
  2. `supabase db query --remote --file <fichier>.sql` l'importe en une seule transaction. Le fichier ajoute ou met à jour, **ne supprime rien** : supprimer une recette effacerait en cascade les favoris, dossiers et swipes qui la mentionnent.
  3. Résultat : les 14 tables ont exactement le même nombre de lignes que dans BigQuery, sans aucun lien orphelin. Par l'API publique, le catalogue complet (300 recettes) se lit en une requête : 194 Ko, 55 Ko compressés.
- [ ] **Même import sur la production**, une fois le projet créé.
- [ ] **Qualité des données** (à corriger à la source ou dans Supabase) : 32 recettes sans type de plat, 1 recette affichée à 0 minute.
- [ ] **Si Dataiku produit encore des recettes** (décidé en phase 0), automatiser la copie avec GitHub Actions (gratuit pour un dépôt public) : un workflow hebdomadaire, qu'on peut aussi lancer à la main, qui :
  1. lit les tables `dim_*`, `fact_*` et les étapes dans BigQuery, avec un compte de service **en lecture seule** dont la clé est rangée dans les secrets du dépôt ;
  2. insère ou met à jour les lignes dans Supabase (`insert … on conflict do update`), via l'adresse de connexion Postgres, elle aussi en secret.

  Autre option : si l'équipe contrôle Dataiku, lui faire écrire directement dans Postgres. Sinon, Supabase devient la seule source et les recettes se modifient là.
- [x] **Copier les photos dans le bucket `recettes`** du projet de test (fait le 9 décembre 2026). Elles étaient dans un dossier `staging` du bucket de Dataiku, qui peut disparaître à tout moment.
  1. Téléchargement des 299 photos référencées par `fact_recette_base.photo`, par leur adresse publique (`https://storage.googleapis.com/gcs_dataiku/dataiku/staging/node_7e227912/ECODIETYNOV/0RUJIdkr/<nom>`) : 36 Mo, 296 JPEG et 3 PNG. Une recette n'a pas de photo.
  2. Envoi tel quel, sous le même nom, avec `supabase --experimental storage cp <fichier> ss:///recettes/<nom> --remote --cache-control "max-age=2592000"` (cache navigateur de 30 jours). Envoyer un fichier à la fois : avec 6 envois en parallèle, 90 sur 298 ont échoué ; relancés un par un, tous sont passés.
  3. Vérification : 299 objets dans le bucket, chacun identique octet par octet à l'original.

  Nouvelle adresse d'une photo : `https://<projet>.supabase.co/storage/v1/object/public/recettes/<nom>`.
- [ ] **Même copie sur la production**, une fois le projet créé.
- [x] ~~Changer `kGcpImageBaseUrl` au moment de la bascule~~ : inutile. En mode Supabase, l'app prend l'adresse des photos dans le bucket `recettes` du projet configuré (`recetteImageBaseUrl`, déduite de `SUPABASE_URL`). `kGcpImageBaseUrl` ne sert plus qu'en mode `gcp_bridge`.
- [ ] **Plus tard : convertir les photos en WebP**, avec une miniature pour les cartes de l'accueil. Le trafic serait divisé par cinq environ. Cela change les noms de fichiers : il faudra mettre à jour `fact_recette_base.photo` en même temps.

  Ne pas recopier les photos servies par le CDN de Marmiton (`assets.afcdn.com`) : elles ne vous appartiennent pas.

## Phase 3 : comptes et e-mails

- [ ] **Configurer un serveur d'envoi d'e-mails (SMTP).** C'est obligatoire avant d'ouvrir l'app : sans lui, Supabase envoie au plus 2 e-mails par heure pour tout le projet (confirmations d'inscription et mots de passe oubliés confondus), depuis une adresse de Supabase, sans garantie de service. La doc annonce aussi un envoi réservé aux membres de l'équipe, mais le 9 décembre 2026 une confirmation est bien partie vers une adresse hors équipe (journal Auth : `mail.send`, type `confirmation`) : ne pas compter sur cette restriction, ni sur son absence. Le modèle d'e-mail « mot de passe oublié », qu'il faut adapter au routage de l'app, demande aussi un SMTP personnalisé. Avec un SMTP personnalisé, la limite passe à 30 par heure, réglable dans Authentication > Rate Limits. Désactiver le suivi des liens chez le fournisseur, qui peut casser les liens de confirmation.
- [ ] **Déclarer les adresses de retour** dans Authentication > URL Configuration > Redirect URLs. L'app envoie sa propre adresse avec chaque demande ; Supabase ne l'accepte que si elle est dans cette liste :
  - projet de test : `http://localhost:8099/**` (l'app compilée servie en local) ;
  - production : `https://ecodiet.github.io/ecodiet_web/**`.
- [ ] **Modifier le modèle d'e-mail « Reset password »** (Authentication > Emails > Templates), **une fois le SMTP configuré** : sans SMTP personnalisé, Supabase bloque la modification des modèles (« Set up custom SMTP to edit the source », constaté le 9 décembre 2026). Remplacer le lien `{{ .ConfirmationURL }}` par :
  ```html
  <a href="{{ .RedirectTo }}#/reset_password?token={{ .TokenHash }}">Choisir un nouveau mot de passe</a>
  ```
  Pourquoi : le lien par défaut passe par Supabase et revient avec des paramètres que l'app, avec ses adresses en `#`, ne lirait pas. Avec ce modèle, le lien ouvre directement la page `#/reset_password` de l'app avec le jeton ; l'app le vérifie (`verifyOTP`), enregistre le nouveau mot de passe, puis déconnecte. Ça marche même si le lien est ouvert dans un autre navigateur que celui de la demande.
- [ ] **Tester en réel le lien « mot de passe oublié »** sur le projet de test, une fois le SMTP et le modèle réglés. L'inscription, la confirmation de l'adresse et la connexion, elles, marchent avec les modèles par défaut. Le code est prêt et testé avec des réponses simulées (`test/supabase_account_test.dart`).
- [x] **Stratégie pour les comptes existants : repartir de zéro** (décidé le 9 décembre 2026). Les empreintes actuelles (SHA-256 sans sel) ne pouvaient de toute façon pas être importées dans Supabase Auth. Il n'y a donc rien à récupérer : ni comptes, ni données restées dans les navigateurs.
- [ ] **Prévenir les anciens utilisateurs, si ce sont de vraies personnes** : par exemple un message sur la page de connexion (« Nouvelle version : crée un nouveau compte »), et le conseil de changer leur mot de passe ailleurs s'ils l'y réutilisent, puisque son empreinte a été exposée.
- [x] **Sort des 431 swipes de `recettes_tinder`** (décidé le 9 décembre 2026) : ils ne sont pas repris. Ils restent dans BigQuery jusqu'à la décision sur Google (phase 7), et disparaîtront avec lui. Pas de message prévu pour les anciens utilisateurs.

## Phase 4 : réécrire la couche de données de l'app

**Méthode retenue (9 décembre 2026).** Plutôt que de découper `EcoDietApi` en deux classes d'un coup, chaque domaine reçoit un lecteur Supabase dans son propre fichier, et `EcoDietApi` lui délègue quand `DATA_PROVIDER=supabase`. Les domaines pas encore migrés passent toujours par le bridge : l'app reste utilisable à chaque étape, et chaque domaine se teste seul. Le découpage en classes se fera en phase 7, quand le bridge disparaîtra.

- [x] **Lire la configuration au démarrage** (`main.dart`) : `_environmentValue()` lit maintenant `SUPABASE_URL` et `SUPABASE_ANON_KEY`, que `deploy.yml` passe déjà depuis les secrets GitHub. Avec `DATA_PROVIDER=supabase` et les deux valeurs, `api.configureSupabase()` est appelé ; sinon, rien ne change. Seule la clé publique (`anon` ou `publishable`) va dans l'app. La production reste sur `DATA_PROVIDER=gcp_bridge` (`assets/env.production`).
- [x] **Ajouter `supabase_flutter`** (2.18.4) pour les comptes : il garde la session dans le navigateur et la renouvelle seul. `Supabase.initialize` est appelé au démarrage avec `detectSessionInUri: false` : l'app traite elle-même les liens des e-mails. Le catalogue n'en a pas besoin : il est public, et de simples requêtes HTTP vers l'API REST suffisent.
- [ ] **Écrire la partie Supabase, domaine par domaine**, dans cet ordre (du moins risqué au plus risqué) :

| Ordre | Domaine | Méthodes | Côté Supabase | État |
|---|---|---|---|---|
| 1 | Catalogue | `getAllRecettesPreview`, `getRecetteComplete`, `getAllIngredients` | vues `v_recette_preview` et `v_recette_complete`, photos du bucket `recettes` | ✅ Fait |
| 2 | Comptes | `register`, `login`, `logout`, `restoreSession`, `currentUser`, `isLoggedIn`, `requestPasswordReset`, `confirmPasswordReset`, `isPseudoAvailable`, `isEmailAvailable` | Supabase Auth, fonction `pseudo_disponible`. L'e-mail n'est pas vérifié à l'avance : l'inscription tranche | ✅ Fait (mot de passe oublié : essai réel après le SMTP) |
| 3 | Favoris | `addToFavorites`, `removeFromFavorites`, `toggleFavorite`, `isFavorite`, `getFavoriteIds`, `getFavorites` | document `user_state` (voir plus bas) | ✅ Fait |
| 4 | Dossiers | `createFolder`, `getFolders`, `updateFolder`, `renameFolder`, `deleteFolder`, `addRecipeToFolder`, `removeRecipeFromFolder`, `getRecipesInFolder` | document `user_state` | ✅ Fait |
| 5 | Profil | `updateProfile`, `getUserPreferences`, `saveUserPreferences` | `utilisateurs` (nom, régime, allergies) et document `user_state` | ✅ Fait |
| 6 | Goûts | `getTasteProfile`, `saveTasteProfile` | `user_swipe`, `v_user_swipe_courant`, en gardant le fonctionnement « hors ligne d'abord » | ✅ Fait |
| 7 | Quiz | `getAllQuizzes`, `getQuizById`, `getQuizQuestions`, `saveQuizScore` | `quiz`, `quiz_question`, `quiz_option`, `user_quiz_score` | ✅ Fait (contenu de démonstration seulement, voir phase 5) |

**Catalogue : ce qui a été fait.**

- `lib/services/supabase_catalog.dart` lit les deux vues avec la clé publique. Elles renvoient le même format que `server/auth` : `EcoDietApi` réutilise sa lecture existante (`_recettePreviewFromCatalogRow`, `_recetteCompleteFromBridgeMap`).
- Si Supabase ne répond pas, la lecture renvoie `null` et l'app se replie sur le bridge, comme avant.
- Les photos viennent du bucket `recettes` du même projet (`recetteImageBaseUrl`).
- `getAllAllergenes`, `getAllRegimes`, `getAllTypesPlat` et `getAllEquipements` restent vides, comme aujourd'hui : l'accueil construit ses filtres à partir des recettes. Les brancher sur les tables `dim_*` changerait les listes affichées, ce qui est une décision à part.
- Tests : `test/supabase_catalog_test.dart` (8 tests, réponses de Supabase simulées). `flutter analyze` ne signale rien ; les 155 tests passent.
- Essai réel le 9 décembre 2026, sur le projet de test : accueil et fiche recette affichés ; une requête pour tout le catalogue, une par fiche ; 25 photos venues du bucket `recettes`, aucune de Google ; aucun appel au bridge sans connexion ; aucune erreur dans la console.
- Après la fusion de `main` le 9 décembre 2026 (impact carbone, badge « De saison », tri par impact) : les badges et le bloc « Impact carbone » des fiches marchent avec les recettes de Supabase. Ils se calculent dans l'app à partir de la liste d'ingrédients, que `v_recette_preview` fournit sous la même forme que le bridge.

**Comptes et données du compte : ce qui a été fait.**

- `lib/services/supabase_account.dart` : inscription, connexion, déconnexion, mot de passe oublié et disponibilité du pseudo avec Supabase Auth ; lecture et écriture du profil (`utilisateurs`) et du document `user_state`. Les erreurs de Supabase sont traduites en messages en français.
- **Un document par compte plutôt que des tables par domaine.** L'app gardait déjà favoris, dossiers, préférences et nom sur l'appareil, et `server/auth` les synchronisait en un seul document (`/me/state`). La migration `20261209150000_donnees_compte.sql` crée l'équivalent dans Supabase : la table `user_state`, une ligne par compte, que seul son propriétaire peut lire et modifier. L'app reste utilisable hors connexion, et le code des favoris et des dossiers ne change presque pas. Les tables `user_favorite`, `user_folder`, `folder_recette`, `user_regime` et `user_allergene` restent vides : à supprimer en phase 7, ou à remplir plus tard si on veut des statistiques en SQL.
- Le régime, les allergies et le nom modifiés dans le profil sont aussi recopiés dans `utilisateurs`.
- L'inscription ne connecte pas, comme avant. Si Supabase demande de confirmer l'adresse, l'app le dit après l'inscription, et à la connexion tant que ce n'est pas fait.
- **Plus aucune donnée de compte n'est envoyée au bridge** avec les comptes Supabase : ni inscription, ni favoris, ni swipes. Les swipes restent sur l'appareil jusqu'à la migration des goûts.
- Reprise de session : refusée si la session Supabase a expiré ou appartient à un autre compte. La déconnexion après 2 heures d'inactivité est conservée.
- Tests : `test/supabase_account_test.dart` (17 tests). `flutter analyze` ne signale rien ; les 172 tests passent.
- Essai réel le 9 décembre 2026, sur le projet de test, avec un vrai compte :
  - inscription : compte créé, adresse confirmée par le lien de l'e-mail (modèle par défaut), profil créé automatiquement dans `utilisateurs` et complet (nom, prénom, pseudo, régime) ;
  - connexion puis ajout d'un favori : un document `user_state` relié au compte, contenant le favori, qui désigne bien une recette existante ;
  - l'app ne s'est adressée qu'à Supabase : connexion, profil, document, catalogue, photos. Aucun appel au bridge, aucune photo Google, aucune erreur dans la console.
  - Pas encore essayé en réel : mot de passe oublié (il faut d'abord le SMTP).
- Second essai réel le 9 décembre 2026, avec le même compte :
  - dossiers : un dossier créé depuis le profil, puis une recette ajoutée depuis sa fiche. Le document `user_state` contient le dossier et sa recette ; après rechargement, le profil affiche « 1 recette » et le dossier s'ouvre sur la bonne recette ;
  - profil : nom, régime et allergies modifiés, puis remis comme avant. Chaque enregistrement arrive dans `utilisateurs`, y compris un régime vidé ; les codes de régime sont ceux de l'inscription (`flexitarian`, `omnivore`…) ;
  - l'app n'a contacté que Supabase pour les données. Aucun appel au bridge, aucune erreur dans la console.

**Goûts (swipes) : ce qui a été fait.**

- L'app gardait déjà ses votes sur l'appareil et les renvoyait tant que le serveur ne les avait pas reçus. Avec les comptes Supabase, l'envoi va dans `user_swipe` et la lecture vient de `v_user_swipe_courant` (le dernier vote par recette), seulement pour la personne connectée.
- L'app renvoie tous ses votes à chaque envoi. La migration `20261209160000_swipes_sans_doublon.sql` ajoute un index unique (compte, recette, instant du vote) : un vote déjà reçu est ignoré au lieu d'être recopié.
- Les votes faits pendant l'inscription, avant la confirmation de l'adresse, restent sur l'appareil et partent à la première connexion (vérifié par les tests, pas encore en réel).
- Tests : 4 de plus dans `test/supabase_account_test.dart`. `flutter analyze` ne signale rien ; les 176 tests passent.
- Essai réel le 9 décembre 2026 : 12 swipes (8 « ça me tente », 4 « pas pour moi ») → 12 lignes dans `user_swipe`, reliées au compte, envoyées en une seule requête. Après rechargement de l'app : votes relus depuis Supabase, rien de renvoyé, toujours 12 lignes. La session a été reprise toute seule au rechargement. Aucun appel au bridge, aucune erreur.

**Quiz : ce qui a été fait.**

- L'écran des quiz existait déjà, mais restait caché : les fonctions de lecture renvoyaient une liste vide. Avec Supabase, la liste des quiz, un quiz et ses questions sont lus avec la clé publique (`SupabaseCatalog`). Les questions arrivent avec leurs réponses en une seule requête (`select=*,quiz_option(*)`).
- Le score d'un quiz terminé est enregistré dans `user_quiz_score` pour la personne connectée ; sans connexion, rien n'est envoyé.
- Les bonnes réponses (`quiz_option.is_correct`) sont lisibles par tous : l'app en a besoin pour corriger sur place. Ça convient à un quiz pour apprendre ; ce serait à revoir pour un concours.
- `getUserQuizScores` et `getBestQuizScore` restent vides : l'app ne les appelle pas (voir phase 7).
- Tests : 4 dans `test/supabase_catalog_test.dart` et 2 dans `test/supabase_account_test.dart`. Les 182 tests passent.
- Essai réel le 9 décembre 2026, avec le quiz de démonstration : section « Testez vos connaissances » affichée sur l'accueil, 3 questions avec leurs explications, score de 2 sur 3 affiché puis enregistré, relié au compte. Aucun appel au bridge, aucune erreur.

**Lancer l'app en local sur le projet de test** (la clé publique se trouve dans le tableau de bord, Project Settings > API Keys) :

```bash
~/development/flutter/bin/flutter run -d chrome --dart-define=DATA_PROVIDER=supabase --dart-define=SUPABASE_URL=https://pugsudoddjlmiyzjdcxq.supabase.co --dart-define=SUPABASE_ANON_KEY=<clé publique>
```

- [ ] **Tests des domaines suivants** (goûts, quiz) : sur le modèle de `test/supabase_catalog_test.dart` et `test/supabase_account_test.dart`. Les tests des fonctions pures et des contrôleurs ne changent pas.

## Aperçu en ligne de la branche (Vercel)

**Constat (9 décembre 2026).** Le projet Vercel `ecodiet-web` (compte `cc1337xs-projects`) n'héberge pas l'app : son Root Directory est `server/auth`, et il n'a aucune variable d'environnement. Le serveur exige `AUTH_SECRET` et `USERS_TABLE` dès le démarrage, donc il répond 500, et le site public ne l'appelle pas (pas d'`AUTH_URL` dans `assets/env.production`). Le site public est uniquement sur GitHub Pages. Vercel créait quand même un aperçu de `server/auth` pour chaque branche envoyée, sans effet. **Projet `ecodiet-web` supprimé le 9 décembre 2026**, avec ton accord : il ne servait à rien, et aucune règle de GitHub n'exigeait sa coche. `ecodiet-web.vercel.app` répond désormais 404.

**Le projet Vercel `ecodiet_app`, pour essayer l'app de la branche en ligne.** Il compile la racine du dépôt. `scripts/vercel_build.sh` fait le travail : Vercel n'a pas Flutter, donc le script télécharge la version de `deploy.yml` (3.44.0), puis compile l'app avec les variables Supabase. Sans ces variables, la compilation s'arrête avec un message, au lieu de produire une app qui parlerait à Google. La production (`main`) n'y est jamais compilée : le site public reste sur GitHub Pages. Les aperçus sont protégés par Vercel : il faut être membre de l'équipe pour les ouvrir. **Pas de `vercel.json` dans le dépôt** : essayé le 9 décembre 2026, l'ancien projet `ecodiet-web` le lisait aussi, alors que son dossier racine était `server/auth`. Il lançait le script depuis ce dossier et échouait. Ce projet est supprimé, mais tout autre projet Vercel relié au dépôt ferait de même. Les commandes sont donc réglées dans le tableau de bord du projet `ecodiet_app`, et rappelées en tête du script.

Réglages faits le 9 décembre 2026 :

- [x] **Projet créé** par import du dépôt, nommé `ecodiet_app` : Framework Preset `Other`, Root Directory à la racine, Install Command `bash scripts/vercel_build.sh install`, Build Command `bash scripts/vercel_build.sh build`, Output Directory `build/web`, relié à `EcoDiet/ecodiet_web` (production : `main` ; aperçus : toutes les autres branches). L'import depuis l'adresse de la branche a publié la branche telle quelle en production, sans compilation (le script n'était pas encore sur GitHub) : les fichiers du dépôt étaient lisibles sur `ecodietweb.vercel.app`. Rien qui ne soit déjà public sur GitHub, mais **le domaine a été retiré** du projet (Settings > Domains) : il répond 404. À refaire avec un autre import : importer le dépôt, pas une branche.
- [x] **Ne jamais compiler `main`** : Settings > Build and Deployment > Ignored Build Step > « Only build pre-production ». C'est ce réglage qui empêche de publier `main` ici.
- [x] **Variables**, environnement **Preview seulement** : `DATA_PROVIDER` = `supabase` et `SUPABASE_URL` = l'adresse du projet de test (type Config) ; `SUPABASE_ANON_KEY` = la clé publique `sb_publishable_…` de Supabase > Project Settings > API Keys (type Secret, collée par toi). Jamais la clé secrète ni `service_role`. Le 9 décembre 2026, un texte ressemblant à un mot de passe a été collé à la place de la clé (le bouton « copier » de Supabase n'avait pas rempli le presse-papiers) : l'aperçu ne pouvait pas se connecter. Depuis, `scripts/vercel_build.sh` refuse toute valeur qui ne commence pas par `sb_publishable_`, signale une clé secrète, et n'affiche jamais la valeur.
- [x] **Protection** : les adresses de déploiement demandent une connexion Vercel (vérifié : redirection vers la connexion).
- [x] **Adresse de retour** dans Supabase (projet de test) > Authentication > URL Configuration > Redirect URLs : `https://*-cc1337xs-projects.vercel.app/**`. Plus large que le nom du projet, parce que Vercel transforme le tiret bas de `ecodiet_app` dans ses adresses ; le motif ne couvre que les déploiements de l'équipe Vercel.
- [x] **Premier aperçu** compilé le 9 décembre 2026 en environ 3 minutes : `ecodietapp-git-migration-supabase-cc1337xs-projects.vercel.app` (le tiret bas a disparu du nom). L'adresse de Supabase est bien dans l'app compilée ; l'accès demande une connexion Vercel.

## Phase 5 : contenu des quiz

Peut avancer en parallèle de la phase 4.

Le contenu des quiz est une donnée, comme le catalogue : il ne va pas dans les migrations, mais dans `supabase/quiz/`, un fichier SQL par lot de quiz, rejouable.

- [x] **Quiz de démonstration** (`supabase/quiz/demo.sql`) : 1 quiz, 3 questions, repris de l'ancienne base de démonstration avec les accents corrigés. Chargé sur le projet de test le 9 décembre 2026. **À ne pas charger en production.**
- [ ] Écrire les quiz à la main, ou les générer à partir des recettes avec un LLM en lot (par exemple l'offre gratuite de Gemini, sans aucune donnée d'utilisateur).
- [ ] Faire relire chaque question par un humain avant de l'insérer dans `quiz`, `quiz_question` et `quiz_option`.

## Phase 6 : bascule

- [x] Remplir le projet de production : schéma, recettes, comptes selon la stratégie de la phase 3. **Avec un seul projet (9 décembre 2026)** : rien à importer, tout y est déjà. Aucun nettoyage obligatoire : les 2 comptes sont ceux de l'équipe, et le quiz de démonstration remplit une page aujourd'hui vide sur le site en mode Google.
- [x] **Site URL et Redirect URLs** du projet réglés pour le site public (9 décembre 2026) : Site URL `https://ecodiet.github.io/ecodiet_web/` (au lieu de `http://localhost:3000`), et `https://ecodiet.github.io/ecodiet_web/**` ajoutée aux Redirect URLs. Sans effet sur le site actuel, qui ne passe pas par Supabase.
- [x] **Contrôle de sécurité refait** avec la clé publique (9 décembre 2026) : un visiteur anonyme lit le catalogue (tables `dim_*`, `fact_*`, vues `v_recette_*`) et le quiz ; toutes les tables de comptes (`utilisateurs`, `user_*`, `folder_recette`, `v_user_swipe_courant`) répondent 401, en lecture comme en écriture. Conseiller de sécurité : les trois avertissements déjà acceptés en phase 1, rien de nouveau.
- [x] **`assets/env.production` passé à `DATA_PROVIDER=supabase` sur la branche** (9 décembre 2026). Les valeurs du bridge restent : le catalogue s'y replie si Supabase ne répond pas.
- [x] **Garde-fou dans `deploy.yml`** : avec `DATA_PROVIDER=supabase`, le déploiement s'arrête si les secrets manquent, si `SUPABASE_ANON_KEY` n'est pas une clé `sb_publishable_…` ou si `SUPABASE_URL` n'est pas en `https://<ref>.supabase.co`. Le site en ligne ne change alors pas. Les valeurs ne sont jamais affichées.
- [x] **Essai d'une compilation identique à GitHub Pages** (9 décembre 2026) : `--base-href /ecodiet_web/`, configuration lue dans `assets/env.production` (sans `--dart-define=DATA_PROVIDER`), servie en local sous `/ecodiet_web/`. Mode Supabase actif, 300 recettes et photos lues dans Supabase, aucun appel au bridge, aucune erreur. 197 tests réussis, analyse sans remarque.
- [ ] Vérifier que les secrets GitHub `SUPABASE_URL` et `SUPABASE_ANON_KEY` désignent le projet de **production** : `deploy.yml` les passe à la compilation. Tant que `DATA_PROVIDER` vaut `gcp_bridge`, l'app les ignore.
- [x] **Secrets GitHub remplacés** le 9 décembre 2026 : `SUPABASE_URL` et `SUPABASE_ANON_KEY` existaient déjà, venus d'un essai Supabase d'avril-mai 2026 vers un autre projet. Le secret `SUPABASE_SERVICE_KEY` du même essai, utilisé par aucun workflow, a été supprimé le même jour.
- [x] **Fusion de `migration-supabase` dans `main`** le 9 décembre 2026 (pull request EcoDiet/ecodiet_web#45, commit de fusion `e559d2b`). Déploiement GitHub Pages réussi : analyse, tests, garde-fou des secrets, compilation, publication.
- [x] **Site public vérifié** juste après : `https://ecodiet.github.io/ecodiet_web/` lit `DATA_PROVIDER=supabase`, l'app est compilée pour le projet `pugsudoddjlmiyzjdcxq` avec la clé publique, le catalogue répond (300 recettes), lien « Mot de passe oublié ? » présent, aucun appel au bridge, aucune erreur dans la console. Connexion d'un vrai compte essayée ensuite sur le site public : elle fonctionne.
- [x] ~~Envoyer les e-mails de réinitialisation~~ : sans objet, les anciens comptes sont abandonnés sans message (décisions et phase 3).
- [ ] Surveiller une à deux semaines : connexions, erreurs dans la console, journaux Supabase.
- [ ] ~~**Retour arrière possible** en remettant `DATA_PROVIDER=gcp_bridge`.~~ Plus possible depuis le retrait du code du bridge (nettoyage C4, voir [CLEANUP.md](CLEANUP.md)) : il faudrait reprendre une ancienne version du code. Attention : les comptes et favoris créés entre-temps dans Supabase n'existent pas dans BigQuery.

## Phase 7 : nettoyer et fermer l'ancien système

**État au 11 décembre 2026** : la partie code est faite (cases cochées). Restent les opérations chez Google, Vercel et Supabase, qui demandent une décision et ne se font pas depuis le dépôt.

- [x] Supprimer le code du bridge dans `EcoDietApi`, le code de stockage local devenu inutile et les variables `GCP_BRIDGE_*`. Fait le 11 décembre 2026 (CLEANUP.md, C3 et C4).
- [x] Alléger `EcoDietApi` (fait le 11 décembre 2026, CLEANUP.md C1 à C7 ; l'API est aussi découpée par domaine dans `lib/services/api/`) : ne garder que les méthodes que l'app appelle. Ne sont jamais appelées : `getAllRecettes`, `getRecetteById`, `getRecettesPreview`, `getAllOccasions`, `getAllTempsBins`, `getUserQuizScores`, `getBestQuizScore`. Les faux des tests (`_FakeApi`) passent par `noSuchMethod` : ils restent valables.
- [ ] **Fermer la faille pour de bon** :
  - arrêter le bridge Cloud Run, ou au minimum retirer `dim_utilisateur` des tables servies par `?table=` et supprimer `POST /users` ;
  - supprimer `dim_utilisateur` dans BigQuery (e-mails, empreintes, mesures de santé) : les comptes ne sont pas repris. Une fois vérifié que rien n'en dépend (phase 0), et avec ton accord, puisque c'est chez Google.
- [x] Archiver `server/auth`, devenu inutile, et les anciens fichiers SQL de `database/` (la source de vérité est `supabase/`). Supprimés le 11 décembre 2026 (CLEANUP.md, C2), avec les scripts d'export BigQuery ; ils restent dans l'historique Git. (Le projet Vercel `ecodiet-web`, qui le compilait, est déjà supprimé.)
- [ ] Garder ou supprimer le projet Vercel `ecodiet_app` (aperçus de branches) une fois la bascule faite, et retirer alors `https://*-cc1337xs-projects.vercel.app/**` des Redirect URLs.
- [ ] Décider du sort de BigQuery, Dataiku et du bucket des photos, selon la décision de la phase 0. Ne rien supprimer chez Google avant d'avoir vérifié que la production tourne sans.
- [ ] Si des analyses ont besoin des données d'utilisateurs, ajouter un export de Supabase vers BigQuery dans le workflow hebdomadaire, sans e-mails ni mots de passe.
- [x] Mettre à jour `README.md`, `.env.example` et `deploy.yml` (retirer ce qui ne sert plus). Fait le 11 décembre 2026 (CLEANUP.md, C4 et C8).
- [x] Corriger le lien « site » du dépôt sur GitHub (roue dentée à côté de About), qui pointait vers `ecodiet-web.vercel.app`, l'ancien projet Vercel de `server/auth`, supprimé (404). Fait le 9 décembre 2026. Le site public est `https://ecodiet.github.io/ecodiet_web/` (depuis le passage du dépôt dans l'organisation EcoDiet ; l'ancienne adresse `gdemerges.github.io/ecodiet_web` répond 404).
- [ ] Optionnel : ne plus rien charger chez Google. Flutter télécharge encore son moteur d'affichage (CanvasKit, sur `www.gstatic.com`) et des polices de secours pour les emojis et les symboles (`fonts.gstatic.com`). `flutter build web --no-web-resources-cdn` sert le moteur avec le site ; les polices de secours demandent un réglage à part. Rien à voir avec les données : à faire seulement si l'on veut zéro appel à Google.
- [ ] Garder le projet gratuit actif : il est mis en pause après une semaine sans activité. La synchronisation hebdomadaire y contribue, mais vérifier que les conditions de Supabase le permettent. Avant une démo, ouvrir le site quelques jours avant.

## Phase 8 (bonus) : recettes similaires

- [ ] Activer l'extension `pgvector`.
- [ ] Dans le workflow hebdomadaire, calculer les vecteurs des recettes avec un modèle multilingue (gratuit, sur la machine GitHub), puis enregistrer pour chaque recette ses 10 plus proches voisines.
- [ ] Afficher « Recettes similaires » sur la page recette, et ajouter un bonus dans le score « Juste pour vous » pour les voisines des recettes aimées.

## Phase 9 (plus tard) : passer en autohébergé

**À respecter dès maintenant**, pour que cette phase reste simple :

- toute modification de la base passe par `supabase/migrations/` ;
- le code des fonctions serveur (Edge Functions, par exemple un assistant IA) va dans `supabase/functions/` ;
- chaque réglage fait dans le tableau de bord est noté dans la section « Réglages faits dans le tableau de bord » ci-dessous ;
- n'utiliser que des fonctionnalités disponibles en autohébergé : base, comptes, stockage, fonctions et temps réel le sont.

**Le serveur :**

- [ ] Louer une machine d'au moins 4 Go de mémoire, 2 processeurs et 40 Go de disque (minimum indiqué par Supabase).
- [ ] Installer Docker, puis Supabase avec le dossier `docker/` du dépôt officiel.
- [ ] Générer de nouveaux secrets dans `.env`, directement sur le serveur : mot de passe Postgres, secret des jetons, clés `anon` et `service_role`, identifiants du tableau de bord.
- [ ] Mettre un proxy HTTPS (Caddy, par exemple) devant Supabase, avec un nom de domaine. Pare-feu : seuls les ports 22, 80 et 443 sont ouverts ; Postgres et le tableau de bord ne sont jamais exposés.
- [ ] Brancher le SMTP (voir phase 3).
- [ ] Sauvegarder la base chaque jour (`pg_dump`), copier la sauvegarde **hors** du serveur, et tester une restauration.
- [ ] Mettre en place une alerte si le site ne répond plus, et les mises à jour de sécurité automatiques du système.

**La bascule :**

- [ ] Aligner les versions : la version hébergée a parfois de l'avance (version de Postgres, colonnes des comptes ou du stockage), ce qui peut faire échouer l'import.
- [ ] Faire une répétition complète sur un serveur de test.
- [ ] Exporter la base avec `supabase db dump` et la restaurer avec `psql`, en suivant le guide officiel. Les comptes et leurs mots de passe suivent ; chacun devra seulement se reconnecter une fois.
- [ ] Copier les photos du bucket `recettes`, qui ne font pas partie de l'export.
- [ ] Redéployer les fonctions et refaire les réglages notés ci-dessous.
- [ ] Changer `SUPABASE_URL` et `SUPABASE_ANON_KEY` dans les secrets GitHub, puis redéployer l'app.

## Réglages faits dans le tableau de bord

Tout ce qui n'est pas du SQL, et qu'il faudra refaire sur un autre projet ou en autohébergé. Aucun secret ici : seulement où trouver la valeur.

| Réglage | Où | Projet de test | Production |
|---|---|---|---|
| Accès aux données : Data API activée ; droits automatiques sur les nouvelles tables **non** (les migrations les donnent) ; RLS automatique sur les nouvelles tables **oui** | Création du projet, section Data access | Oui / non / oui | Oui / non / oui |
| Serveur d'envoi d'e-mails (SMTP) | Authentication > Emails > SMTP Settings | | |
| Adresses de retour (Redirect URLs) | Authentication > URL Configuration | `http://localhost:8099/**` ; `https://*-cc1337xs-projects.vercel.app/**` (aperçus Vercel) ; `https://ecodiet.github.io/ecodiet_web/**` (site public, un seul projet pour l'instant) | `https://ecodiet.github.io/ecodiet_web/**` |
| Site URL (adresse par défaut des e-mails) | Authentication > URL Configuration | `https://ecodiet.github.io/ecodiet_web/` | `https://ecodiet.github.io/ecodiet_web/` |
| Limites d'envoi | Authentication > Rate Limits | | |
| Modèle « Reset password » : lien vers `{{ .RedirectTo }}#/reset_password?token={{ .TokenHash }}` (phase 3). Modifiable seulement avec un SMTP personnalisé | Authentication > Emails > Templates | À faire, après le SMTP | À faire, après le SMTP |

---

## Risques et points de vigilance

| Risque | Parade |
|---|---|
| La faille reste ouverte pendant la migration | Déployer `server/auth` d'abord si la migration dure |
| Le lien « mot de passe oublié » ne revient pas sur la bonne page (adresses avec `#`) | Le tester dès la phase 3, sur le projet de test |
| E-mails bloqués ou classés en spam | SMTP personnalisé, domaine vérifié, envois étalés |
| Fuite de la clé `service_role` | Uniquement dans les secrets GitHub et les scripts d'administration, jamais dans Flutter ni dans Git |
| Projet gratuit mis en pause | Activité hebdomadaire, vérification avant les démos |
| Données de santé (allergies) | Région Paris, mention dans la politique de confidentialité, aucune donnée d'utilisateur envoyée à une IA gratuite |
| Les mesures saisies à l'inscription (poids, taille, date de naissance) restent aussi dans les métadonnées du compte Supabase, donc dans le jeton de session | Les retirer des métadonnées une fois recopiées dans `utilisateurs`, ou ne plus les demander (décision sur les mesures de santé, phase 0) |
| Une dépendance cachée à BigQuery casse après la bascule | Inventaire de la phase 0, export retour si besoin |
| Trafic gratuit dépassé (5 Go par mois), surtout à cause des photos | Photos en WebP et miniatures ; plus tard, les servir avec le site |
| Une modification faite par clics est perdue au passage en autohébergé | Tout passe par `supabase/migrations/` ; réglages notés dans ce fichier |

## Checklist de fin

- [ ] Inscription, connexion, déconnexion et « mot de passe oublié » fonctionnent pour un compte réel
- [ ] Favoris et dossiers identiques sur deux navigateurs différents
- [ ] Les allergies et le régime filtrent bien l'accueil
- [ ] Les swipes sont enregistrés dans `user_swipe` et le profil de goûts se retrouve sur un autre appareil
- [ ] Au moins un quiz jouable, avec le score enregistré
- [ ] Avec la clé `anon`, impossible de lire les données d'un autre utilisateur
- [ ] Le bridge est arrêté et les empreintes de mot de passe sont supprimées de BigQuery
- [ ] `flutter analyze` et `flutter test` passent dans GitHub Actions
- [ ] README à jour

## Sources des limites citées

- [Supabase, SMTP personnalisé](https://supabase.com/docs/guides/auth/auth-smtp) et [limites de débit](https://supabase.com/docs/guides/platform/rate-limits)
- [Supabase, régions](https://supabase.com/docs/guides/platform/regions) et [RGPD](https://supabase.com/docs/guides/security/gdpr-compliance)
- [Supabase, tarifs et offre gratuite](https://supabase.com/pricing)
- [Supabase, autohébergement avec Docker](https://supabase.com/docs/guides/self-hosting/docker) et [restaurer un projet hébergé en autohébergé](https://supabase.com/docs/guides/self-hosting/restore-from-platform)
- [Supabase, CLI](https://supabase.com/docs/guides/local-development/cli/getting-started)
