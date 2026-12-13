# Base de données Supabase

Ce dossier décrit **toute** la base d'EcoDiet : tables, règles de sécurité (RLS), fonctions, vues, bucket des photos. Recréer la base ailleurs (autre projet, serveur autohébergé) revient à rejouer ces fichiers, plus les réglages notés dans [BETA.md](../docs/BETA.md).

| Fichier | Contenu |
|---|---|
| `migrations/20261209120000_schema_initial.sql` | Catalogue (`dim_*`, `fact_*`), données des utilisateurs, quiz, RLS, droits |
| `migrations/20261209120100_profil_utilisateur.sql` | Pseudo, objectif, régime, allergies, mesures de l'inscription (genre, naissance, taille, poids) ; ligne `utilisateurs` créée à l'inscription ; `pseudo_disponible()` |
| `migrations/20261209120200_user_swipe.sql` | Votes de l'écran « Goûts » et vue du dernier vote |
| `migrations/20261209120300_vue_catalogue.sql` | Vue `v_recette_preview` : une ligne par recette pour l'accueil |
| `migrations/20261209120400_stockage_photos.sql` | Bucket public `recettes` pour les photos |
| `migrations/20261209130000_droits_fonctions.sql` | Retire le droit d'appeler `handle_new_user()` par l'API (conseiller de sécurité) |
| `migrations/20261209140000_vue_recette_complete.sql` | Vue `v_recette_complete` : la fiche complète d'une recette, au format que l'app sait lire |
| `migrations/20261209150000_donnees_compte.sql` | Table `user_state` : favoris, dossiers, préférences et nom de chaque compte, en un document JSON |
| `migrations/20261209160000_swipes_sans_doublon.sql` | Index unique sur les swipes : un vote renvoyé par l'app n'est pas recopié |
| `migrations/20261209170000_recettes_utilisateurs.sql` | Recettes publiées par les utilisateurs : auteur et date sur `fact_recette_base`, fonctions `publier_recette()` et `supprimer_recette()`, envoi des photos dans `recettes/utilisateurs/<id>/` |
| `migrations/20261209180000_profils_abonnements.sql` | Profils publics (`profils` : pseudo, bio, photo, lisibles par tous, écrits seulement par `definir_profil()`), abonnements (`abonnements`), vue `v_profil` avec les compteurs, pseudo et photo de l'auteur dans les vues du catalogue |
| `migrations/20261209190000_portions.sql` | Nombre de portions (`portions`, de 1 à 50) sur `fact_recette_base` et dans les deux vues du catalogue ; nouveau paramètre `p_portions` de `publier_recette()`, facultatif pour l'API |
| `migrations/20261209200000_notes_commentaires.sql` | Notes de 1 à 5 (`notes_recette`, chacun ne lit que la sienne, écrites par `noter_recette()`), commentaires publics (`commentaires`, écrits par `commenter()`, supprimés par leur auteur ou celui de la recette), signalements (`signalements`, `signaler_commentaire()` ; masqué au troisième). Compteurs tenus par déclencheurs dans `recette_stats` ; moyenne, nombre de notes et de commentaires dans les vues du catalogue |
| `migrations/20261210120000_nettoyage_catalogue.sql` | Catalogue importé : publicités et doublons retirés de la liste du matériel, un ingrédient faux corrigé. Peut être rejouée sans effet |
| `migrations/20261210150000_reparation_lignes_coupees.sql` | Ingrédients de 9 recettes coupés à la virgule lors de l'import (« 1 rôti de veau de 1 » et « 5 kg bardé »), recollés. Peut être rejouée sans effet |
| `migrations/20261210170000_compte_officiel_ecodiet.sql` | Compte officiel « ecodiet » : `profils.officiel`, recettes du catalogue à son nom, suppression du compte interdite. **S'arrête sur une erreur si ce compte n'existe pas** : le créer d'abord (voir [BETA.md](../docs/BETA.md), « Compte officiel ») |
| `quiz/demo.sql` | Quiz de démonstration. Le contenu des quiz est une donnée : il n'est pas dans les migrations. Appliquer avec `supabase db query --remote=<identifiant-du-projet> --file supabase/quiz/demo.sql` |
| `seed.sql` | Quelques recettes et un quiz de démonstration, **pour une base locale uniquement** |

## Où en sont les deux projets

| Projet | Identifiant | Migrations appliquées |
|---|---|---|
| Bêta | `acmiombeweljucnhbjts` | Toutes, jusqu'au 10/12/2026 |
| Site public | `pugsudoddjlmiyzjdcxq` | Toutes jusqu'à `20261210150000`, d'après l'historique Git du 10/12/2026. Compte officiel (`20261210170000`) : **à vérifier en ligne** |

La liste exacte est dans Supabase, Database > Migrations de chaque projet.

## Appliquer les migrations

Avec la [CLI Supabase](https://supabase.com/docs/guides/local-development/cli/getting-started), une fois connecté (`supabase login`). Toujours **la bêta d'abord** :

```bash
supabase db push --dry-run --remote=acmiombeweljucnhbjts
```

Cette commande montre ce qui serait appliqué, sans rien changer. Puis, pour l'appliquer :

```bash
supabase db push --remote=acmiombeweljucnhbjts
```

Le projet public (`--remote=pugsudoddjlmiyzjdcxq`) vient ensuite, quand le code qui s'en sert arrive sur `main`.

**Toujours écrire l'identifiant après `--remote=`.** `--remote` seul est accepté aussi, mais vise le dernier projet relié par `supabase link` : avec deux projets, on peut changer le site public en croyant changer la bêta. Sans `--remote`, la commande vise une base locale. (Vérifié dans l'aide de la CLI 3.5.0, sans lancer la commande.)

Seules les migrations pas encore appliquées le sont, et la CLI demande confirmation : relire le nom du projet avant de répondre. Ne jamais mettre le mot de passe de la base dans un fichier du dépôt.

## Règles

1. **Toute modification de la base passe par une nouvelle migration** (`supabase migration new <nom>`), jamais par des clics dans le tableau de bord. Sinon, elle sera perdue lors d'un passage en autohébergé.
2. **Ne jamais modifier une migration déjà appliquée.** Pour corriger, en écrire une nouvelle.
3. **Toute nouvelle table** reçoit la RLS, ses règles, et des droits explicites (`revoke all … from anon, authenticated`, puis `grant` du strict nécessaire), sur le modèle des migrations existantes.
4. **Les réglages qui ne sont pas du SQL** (SMTP, adresses de retour, limites d'envoi) se notent dans [BETA.md](../docs/BETA.md), section « Réglages faits dans les tableaux de bord ».
5. **Aucun secret dans ce dossier** : ni mot de passe de la base, ni clé `service_role`.

Ce dossier est la seule source de vérité de la base. Les anciens fichiers de `database/` (schémas BigQuery et premiers essais Supabase), cités dans les commentaires de certaines migrations, ont été retirés le 11 décembre 2026 ; ils restent dans l'historique Git.
