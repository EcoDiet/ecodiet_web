# Bêta d'EcoDiet

La bêta sert à construire et essayer les nouvelles fonctions (profils, recettes postées par les utilisateurs, abonnements, recherche, reels) avec quelques testeurs, **sans toucher au site public**. Elle a sa propre branche, son propre site et sa propre base.

| | Site public | Bêta |
|---|---|---|
| Branche GitHub | `main` | `beta` |
| Hébergement | GitHub Pages ([deploy.yml](../.github/workflows/deploy.yml)) | Vercel, projet `ecodiet_app` ([scripts/vercel_build.sh](../scripts/vercel_build.sh)) |
| Adresse | https://ecodiet.github.io/ecodiet_web/ | https://ecodiet-beta.vercel.app/ |
| Projet Supabase | `pugsudoddjlmiyzjdcxq` (Irlande) | `ecodiet-beta`, `acmiombeweljucnhbjts` (Paris) |
| Inscriptions | ouvertes | **fermées** : seuls les comptes créés à la main peuvent se connecter |

## Feuille de route

Le but : un réseau social de la cuisine, où chaque recette reçoit automatiquement des scores (carbone, saison, santé, et adéquation à l'objectif de chacun).

| # | Étape | Contenu | État |
|---|---|---|---|
| 1 | Publier une recette | Photo, ingrédients avec quantités, étapes ; scores carbone et saison calculés à la création | **fait** |
| 2 | Profils et abonnements | Pseudo et bio, page publique de chaque utilisateur avec ses recettes, bouton « S'abonner », « par @pseudo » sur les recettes | **fait** |
| 3 | Score santé et portions | Valeurs nutritionnelles des ingrédients depuis la table **Ciqual 2025** de l'ANSES (licence Etalab 2.0 ; extrait de 209 aliments dans `scripts/ciqual2025_extrait.json`, regénéré par `scripts/nutrition_mapping.py`), note A à E calculée avec la méthode du **Nutri-Score** 2023, sous le nom « Score santé » (le logo officiel est une marque de Santé publique France). Pastille sur les cartes, détail pour 100 g et par portion sur la fiche, score en direct dans le formulaire ; nombre de portions demandé à la publication. Calcul aussi pour les 301 recettes du catalogue : toutes notées depuis le 10 décembre (aliments ajoutés aux règles de `scripts/carbone_mapping.py`, comme le gouda, et lignes d'ingrédients coupées à la virgule réparées par la migration `20261210150000_reparation_lignes_coupees.sql`). **Vitamines et minéraux** (19, `lib/services/micronutrients.dart`) : comparés aux valeurs nutritionnelles de référence européennes (VNR) ; repères « riche en » (30 % de la VNR pour 100 g) et « source de » (15 %) sur la fiche, détail par portion en dépliant. Quand Ciqual n'a pas mesuré une valeur, elle est prise chez un aliment proche (liste `COMPLEMENTS` de `scripts/nutrition_mapping.py`, par exemple tomme de Savoie pour une tomme de vache), et les vitamines B12 et D comptent 0 pour les végétaux ; sinon elle compte 0, et l'apport n'est affiché que si 90 % de la masse des ingrédients est connue. Résultat sur le catalogue : 260 des 301 recettes ont les 19 valeurs, toutes en ont au moins 11. Ils ne changent pas le score santé | **fait** |
| 4 | Notes et commentaires | Note de 1 à 5 étoiles (privée ; moyenne publique sur la fiche et les cartes ; pas sur sa propre recette), commentaires signés du pseudo. On supprime ses commentaires et ceux de ses recettes ; un commentaire signalé trois fois est masqué (voir « Modérer les commentaires ») | **fait** |
| 5 | Score « adapté à mon objectif » | Calculé à l'affichage, pour la personne qui regarde (`lib/services/goal_fit.dart`), à partir de son objectif (choisi à l'inscription ou dans Profil > Mon objectif) : calories et protéines pour 100 g et par portion, fibres, score santé, ou impact carbone et saison pour l'objectif carbone. Verdict « très / moyennement / peu adaptée » avec ses raisons sur la fiche, pastille « Pour toi » sur les cartes. Présenté comme une indication, pas comme un conseil médical. Pas de migration : l'objectif est dans `utilisateurs.objectif` | **fait** |
| 6 | Fil et recherche | Onglet « Fil » (`lib/pages/feed/feed_page.dart`) : les recettes des comptes suivis, de la plus récente à la plus ancienne ; tant qu'il est vide, les dernières recettes des autres membres pour trouver qui suivre. Recherche : filtres « Scores » (impact carbone, score santé, très adaptées à mon objectif) et « Communauté » (note minimale, recettes des membres uniquement), tris par score santé, note, objectif et date. Pas de migration : le fil filtre le catalogue déjà chargé avec la liste de ses abonnements | **fait** |
| 7 | Reels | Vidéos courtes du résultat, avec un lien vers la recette et le profil. Demande d'abord de choisir un hébergement vidéo : le plan gratuit de Supabase (1 Go de stockage, 5 Go de trafic par mois) ne tient que quelques dizaines de vidéos | à faire |

Pourquoi Ciqual plutôt qu'Open Food Facts : Open Food Facts décrit surtout des produits emballés (code-barres), alors que les recettes utilisent des ingrédients de base (tomate, farine, poulet), que Ciqual décrit avec leurs macro et micronutriments.

## Travailler sur la bêta

1. **Le code** se modifie sur la branche `beta`. Chaque envoi (`git push`) sur `beta` contrôle la mise en forme, lance l'analyse et les tests, puis recompile le site bêta en quelques minutes. Si une étape échoue, rien n'est publié et la version précédente reste en ligne : le détail est dans le journal de compilation Vercel. Les autres branches ne déclenchent rien sur Vercel.
2. **La base** se modifie, comme toujours, par une nouvelle migration dans [supabase/migrations](../supabase/migrations) (voir [supabase/README.md](../supabase/README.md)). On l'applique **d'abord et seulement** sur la bêta :

   ```bash
   supabase db push --remote=acmiombeweljucnhbjts
   ```

   Ne pas l'appliquer au projet public tant que le code qui s'en sert n'est pas sur `main`.
3. **Récupérer une correction faite sur `main`** : sur la branche `beta`, `git merge main`.
4. **Passer une fonction de la bêta au site public** : une pull request de `beta` (ou d'une branche partie de `beta`) vers `main`, puis, au moment de la fusion, appliquer les nouvelles migrations au projet public (`supabase db push --remote=pugsudoddjlmiyzjdcxq`).

## Ajouter un testeur

Les inscriptions étant fermées, le compte se crée dans Supabase : projet `ecodiet-beta` > **Authentication** > **Users** > **Add user** > **Create new user**. Saisir l'adresse e-mail et un mot de passe provisoire, cocher **Auto Confirm User**. Transmettre le mot de passe au testeur en privé, jamais sur GitHub.

## Contenu de la base bêta

Copié du projet public le 9 décembre 2026 :

- **les migrations** de [supabase/migrations](../supabase/migrations) ;
- **le catalogue** : les 14 tables `dim_*` et `fact_*`, 300 recettes, mêmes nombres de lignes que le projet public ;
- **les 299 photos** utilisées par les recettes, sous le même nom, dans le bucket `recettes` (cache navigateur de 30 jours) ;
- **le quiz de démonstration** ([supabase/quiz/demo.sql](../supabase/quiz/demo.sql)), comme sur le site public.

Aucun compte ni aucune donnée d'utilisateur n'a été copié.

## Modérer les commentaires

Un commentaire signalé par trois comptes différents est masqué : il reste en base, et seul son auteur le voit encore (avec une mention). Pour relire les commentaires masqués, dans le projet `ecodiet-beta` > **SQL Editor** :

```sql
select c.commentaire_id, c.recette_id, p.pseudo, c.texte,
       array_agg(s.motif) as motifs
from commentaires c
join profils p on p.user_id = c.auteur_id
left join signalements s using (commentaire_id)
where c.masque
group by c.commentaire_id, p.pseudo
order by c.cree_le desc;
```

- **Le garder masqué** : rien à faire. Le supprimer : `delete from commentaires where commentaire_id = …;`
- **Le rétablir** (signalements injustifiés) : `delete from signalements where commentaire_id = …;` puis `update commentaires set masque = false where commentaire_id = …;`

## Compte officiel « ecodiet »

Les 300 recettes du catalogue d'origine sont publiées par le compte des développeurs, au pseudo **ecodiet**, marqué officiel (`profils.officiel`). Elles ne comptent pas comme des recettes de membres : le filtre « Recettes des membres uniquement » et l'encart « dernières recettes des membres » du fil les ignorent, et leurs cartes n'affichent pas de pseudo. La fiche affiche « par @ecodiet » avec une coche verte, et le profil @ecodiet liste tout le catalogue.

- **Mise en place**, sur chaque projet Supabase : créer le compte depuis le site, choisir le pseudo `ecodiet` dans Profil, puis appliquer la migration `20261210170000_compte_officiel_ecodiet.sql`. Sans le compte, elle s'arrête sans rien changer.
- **Seule une migration** peut rendre un compte officiel : aucun membre ne peut se donner ce statut depuis l'app.
- **Protection** : supprimer ce compte supprimerait en cascade tout le catalogue ; c'est refusé. Pour le supprimer un jour, passer d'abord `profils.officiel` à `false` par une migration.
- **Nouvelles recettes du catalogue** (import) : leur donner `auteur_id` = l'identifiant du compte officiel, sinon elles n'ont pas d'auteur.

## Réglages faits dans les tableaux de bord

Ils ne sont pas dans le code : à refaire à la main si le projet est recréé.

**Supabase, projet `ecodiet-beta`**

| Où | Réglage |
|---|---|
| Authentication > Sign In / Providers | « Allow new users to sign up » désactivé ; « Confirm email » activé |
| Authentication > URL Configuration | Site URL `https://ecodiet-beta.vercel.app/` ; Redirect URLs `https://ecodiet-beta.vercel.app/**` et `http://localhost:8099/**` |

**Vercel, projet `ecodiet_app`**

| Où | Réglage |
|---|---|
| Settings > Environments > Production | Branche `beta` |
| Settings > Build and Deployment | Install Command `bash scripts/vercel_build.sh install` ; Build Command `bash scripts/vercel_build.sh build` ; Output Directory `build/web` ; Ignored Build Step « Only build production » |
| Settings > Environment Variables (Production) | `SUPABASE_URL=https://acmiombeweljucnhbjts.supabase.co` ; `SUPABASE_ANON_KEY` = clé publique (`sb_publishable_…`) du projet bêta, en type Secret |
| Settings > Domains | `ecodiet-beta.vercel.app`, relié à Production |

Les anciennes variables de l'environnement Preview (qui pointent vers le projet public) ne servent plus, puisque les aperçus ne sont plus compilés.

## Limites du plan gratuit de Supabase

- **Deux projets actifs au plus** par organisation : le projet public et la bêta prennent les deux places.
- **Mise en pause après 7 jours sans activité.** Si personne n'utilise la bêta pendant une semaine, il faut la relancer depuis le tableau de bord (« Restore project ») ; les données sont conservées.
