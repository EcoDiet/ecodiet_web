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
- **Autohébergement plus tard**, comme porte de sortie. C'est le même logiciel : la bascule se prépare dès maintenant (phase 9) et ne demandera pas de changer le code de l'app.
- **Toute la base est décrite dans `supabase/migrations/`** (voir [supabase/README.md](supabase/README.md)). Aucune modification par clics dans le tableau de bord ; les réglages qui ne sont pas du SQL se notent dans la section « Réglages faits dans le tableau de bord ».
- **Les photos quittent Google** pour Supabase Storage, compressées en WebP pour économiser le trafic (5 Go par mois sur l'offre gratuite).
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
- [ ] **Projet de production**, à créer une fois le test validé (l'offre gratuite autorise deux projets actifs). Choisir une région précise dans l'UE, de préférence **West EU (Paris), `eu-west-3`**, plutôt que la région générale « Europe », qui peut placer les données hors de l'UE. Les allergies d'un utilisateur peuvent être considérées comme des données de santé.
- [x] **Appliquer les migrations** de `supabase/migrations/` sur le projet de test (fait le 9 décembre 2026), avec la CLI : `supabase link`, puis `supabase db push` (voir [supabase/README.md](supabase/README.md)). Elles contiennent :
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
  - conseiller de sécurité (`supabase db advisors --remote --type security`) : aucune table sans RLS. Restent deux avertissements acceptés : `pseudo_disponible()` (appelable par les visiteurs, c'est voulu) et `rls_auto_enable()` (créée par Supabase pour l'option « RLS automatique »).

## Phase 2 : charger et synchroniser les recettes

- [x] **Importer le catalogue depuis BigQuery** dans le projet de test (fait le 9 décembre 2026). Script : [scripts/export_catalogue_bigquery.py](scripts/export_catalogue_bigquery.py).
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
- [ ] **Changer `kGcpImageBaseUrl`** dans `ecodiet_api.dart` pour l'adresse publique du bucket de **production**, au moment de la bascule (phase 6). Pas avant : le site en ligne lirait alors les photos du projet de test.
- [ ] **Plus tard : convertir les photos en WebP**, avec une miniature pour les cartes de l'accueil. Le trafic serait divisé par cinq environ. Cela change les noms de fichiers : il faudra mettre à jour `fact_recette_base.photo` en même temps.

  Ne pas recopier les photos servies par le CDN de Marmiton (`assets.afcdn.com`) : elles ne vous appartiennent pas.

## Phase 3 : comptes et e-mails

- [ ] **Configurer un serveur d'envoi d'e-mails (SMTP).** C'est obligatoire : sans lui, Supabase n'envoie des e-mails qu'aux membres de l'équipe du projet, et au plus 2 par heure. Avec un SMTP personnalisé, la limite passe à 30 par heure, réglable dans Authentication > Rate Limits. Désactiver le suivi des liens chez le fournisseur, qui peut casser les liens de confirmation.
- [ ] **Déclarer l'adresse de retour** dans Authentication > URL Configuration : `https://gdemerges.github.io/ecodiet_web/#/reset_password`.
- [ ] **Tester tôt le lien « mot de passe oublié ».** L'app utilise des adresses avec `#`, et Supabase ajoute ses propres paramètres à l'adresse de retour. C'est le point le plus susceptible de poser problème. `ResetPasswordPage` devra récupérer la session de récupération, puis enregistrer le nouveau mot de passe.
- [ ] **Choisir la stratégie pour les comptes existants.** Les empreintes actuelles (SHA-256 sans sel) ne peuvent pas être importées dans Supabase Auth. Deux options :
  - **Importer les e-mails** avec un script d'administration (clé `service_role`, uniquement dans le script et les secrets, jamais dans l'app ni dans Git), puis envoyer à chacun un lien pour choisir un mot de passe. Prévenir les utilisateurs avant, et étaler les envois pour respecter la limite horaire.
  - **Repartir de zéro**, si les comptes sont peu nombreux ou de test, avec une annonce.
- [ ] **Récupérer les données restées sur les appareils.** Les favoris, dossiers, préférences et swipes sont aujourd'hui surtout dans le navigateur. À la première connexion Supabase, l'app envoie cette copie locale vers les tables, sur le modèle de `syncLocalFavorites()`.

## Phase 4 : réécrire la couche de données de l'app

**Méthode retenue (9 décembre 2026).** Plutôt que de découper `EcoDietApi` en deux classes d'un coup, chaque domaine reçoit un lecteur Supabase dans son propre fichier, et `EcoDietApi` lui délègue quand `DATA_PROVIDER=supabase`. Les domaines pas encore migrés passent toujours par le bridge : l'app reste utilisable à chaque étape, et chaque domaine se teste seul. Le découpage en classes se fera en phase 7, quand le bridge disparaîtra.

- [x] **Lire la configuration au démarrage** (`main.dart`) : `_environmentValue()` lit maintenant `SUPABASE_URL` et `SUPABASE_ANON_KEY`, que `deploy.yml` passe déjà depuis les secrets GitHub. Avec `DATA_PROVIDER=supabase` et les deux valeurs, `api.configureSupabase()` est appelé ; sinon, rien ne change. Seule la clé publique (`anon` ou `publishable`) va dans l'app. La production reste sur `DATA_PROVIDER=gcp_bridge` (`assets/env.production`).
- [ ] **Ajouter `supabase_flutter`** avec le domaine des comptes. Le catalogue n'en a pas besoin : il est public, et de simples requêtes HTTP vers l'API REST suffisent.
- [ ] **Écrire la partie Supabase, domaine par domaine**, dans cet ordre (du moins risqué au plus risqué) :

| Ordre | Domaine | Méthodes | Côté Supabase | État |
|---|---|---|---|---|
| 1 | Catalogue | `getAllRecettesPreview`, `getRecetteComplete`, `getAllIngredients` | vues `v_recette_preview` et `v_recette_complete`, photos du bucket `recettes` | ✅ Fait |
| 2 | Comptes | `register`, `login`, `logout`, `restoreSession`, `currentUser`, `isLoggedIn`, `requestPasswordReset`, `confirmPasswordReset`, `isPseudoAvailable`, `isEmailAvailable` | Supabase Auth, fonction `pseudo_disponible`. Pour l'e-mail, se fier à la réponse de l'inscription plutôt qu'à une vérification préalable | |
| 3 | Favoris | `addToFavorites`, `removeFromFavorites`, `toggleFavorite`, `isFavorite`, `getFavoriteIds`, `getFavorites` | `user_favorite` | |
| 4 | Dossiers | `createFolder`, `getFolders`, `updateFolder`, `renameFolder`, `deleteFolder`, `addRecipeToFolder`, `removeRecipeFromFolder`, `getRecipesInFolder` | `user_folder`, `folder_recette` | |
| 5 | Profil | `updateProfile`, `getUserPreferences`, `saveUserPreferences` | `utilisateurs` | |
| 6 | Goûts | `getTasteProfile`, `saveTasteProfile` | `user_swipe`, `v_user_swipe_courant`, en gardant le fonctionnement « hors ligne d'abord » | |
| 7 | Quiz | `getAllQuizzes`, `getQuizById`, `getQuizQuestions`, `saveQuizScore` | `quiz`, `quiz_question`, `quiz_option`, `user_quiz_score` | |

**Catalogue : ce qui a été fait.**

- `lib/services/supabase_catalog.dart` lit les deux vues avec la clé publique. Elles renvoient le même format que `server/auth` : `EcoDietApi` réutilise sa lecture existante (`_recettePreviewFromCatalogRow`, `_recetteCompleteFromBridgeMap`).
- Si Supabase ne répond pas, la lecture renvoie `null` et l'app se replie sur le bridge, comme avant.
- Les photos viennent du bucket `recettes` du même projet (`recetteImageBaseUrl`).
- `getAllAllergenes`, `getAllRegimes`, `getAllTypesPlat` et `getAllEquipements` restent vides, comme aujourd'hui : l'accueil construit ses filtres à partir des recettes. Les brancher sur les tables `dim_*` changerait les listes affichées, ce qui est une décision à part.
- Tests : `test/supabase_catalog_test.dart` (8 tests, réponses de Supabase simulées). `flutter analyze` ne signale rien ; les 155 tests passent.
- Essai réel le 9 décembre 2026, sur le projet de test : accueil et fiche recette affichés ; une requête pour tout le catalogue, une par fiche ; 25 photos venues du bucket `recettes`, aucune de Google ; aucun appel au bridge sans connexion ; aucune erreur dans la console.

**Lancer l'app en local sur le projet de test** (la clé publique se trouve dans le tableau de bord, Project Settings > API Keys) :

```bash
~/development/flutter/bin/flutter run -d chrome --dart-define=DATA_PROVIDER=supabase --dart-define=SUPABASE_URL=https://pugsudoddjlmiyzjdcxq.supabase.co --dart-define=SUPABASE_ANON_KEY=<clé publique>
```

- [ ] **Tests des domaines suivants** : sur le modèle de `test/supabase_catalog_test.dart`. Les tests des fonctions pures et des contrôleurs ne changent pas.

## Phase 5 : contenu des quiz

Peut avancer en parallèle de la phase 4.

- [ ] Écrire les quiz à la main, ou les générer à partir des recettes avec un LLM en lot (par exemple l'offre gratuite de Gemini, sans aucune donnée d'utilisateur).
- [ ] Faire relire chaque question par un humain avant de l'insérer dans `quiz`, `quiz_question` et `quiz_option`.

## Phase 6 : bascule

- [ ] Remplir le projet de production : schéma, recettes, comptes selon la stratégie de la phase 3.
- [ ] Vérifier que les secrets GitHub `SUPABASE_URL` et `SUPABASE_ANON_KEY` désignent le projet de **production** : `deploy.yml` les passe à la compilation. Tant que `DATA_PROVIDER` vaut `gcp_bridge`, l'app les ignore.
- [ ] Passer `DATA_PROVIDER=supabase` dans `assets/env.production`, puis pousser sur `main`. Le déploiement GitHub Pages se fait seul.
- [ ] Envoyer les e-mails de réinitialisation, si c'est l'option choisie, après l'annonce.
- [ ] Surveiller une à deux semaines : connexions, erreurs dans la console, journaux Supabase.
- [ ] **Retour arrière possible** en remettant `DATA_PROVIDER=gcp_bridge`. Attention : les comptes et favoris créés entre-temps dans Supabase n'existent pas dans BigQuery.

## Phase 7 : nettoyer et fermer l'ancien système

- [ ] Supprimer le code du bridge dans `EcoDietApi`, le code de stockage local devenu inutile et les variables `GCP_BRIDGE_*`.
- [ ] Alléger `EcoDietApi` : ne garder que les méthodes que l'app appelle. Ne sont jamais appelées : `getAllRecettes`, `getRecetteById`, `getRecettesPreview`, `getAllOccasions`, `getAllTempsBins`, `getUserQuizScores`, `getBestQuizScore`. Les faux des tests (`_FakeApi`) passent par `noSuchMethod` : ils restent valables.
- [ ] **Fermer la faille pour de bon** :
  - arrêter le bridge Cloud Run, ou au minimum retirer `dim_utilisateur` des tables servies par `?table=` et supprimer `POST /users` ;
  - supprimer les empreintes de mot de passe de `dim_utilisateur` dans BigQuery, une fois vérifié que rien n'en dépend (phase 0).
- [ ] Archiver `server/auth`, devenu inutile, et les anciens fichiers SQL de `database/` (la source de vérité est `supabase/`).
- [ ] Décider du sort de BigQuery, Dataiku et du bucket des photos, selon la décision de la phase 0. Ne rien supprimer chez Google avant d'avoir vérifié que la production tourne sans.
- [ ] Si des analyses ont besoin des données d'utilisateurs, ajouter un export de Supabase vers BigQuery dans le workflow hebdomadaire, sans e-mails ni mots de passe.
- [ ] Mettre à jour `README.md`, `.env.example` et `deploy.yml` (retirer ce qui ne sert plus).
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
| Adresse du site et adresses de retour | Authentication > URL Configuration | | |
| Limites d'envoi | Authentication > Rate Limits | | |
| Modèles d'e-mails | Authentication > Emails > Templates | | |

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
