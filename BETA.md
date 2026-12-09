# Bêta d'EcoDiet

La bêta sert à construire et essayer les nouvelles fonctions (profils, recettes postées par les utilisateurs, abonnements, recherche, reels) avec quelques testeurs, **sans toucher au site public**. Elle a sa propre branche, son propre site et sa propre base.

| | Site public | Bêta |
|---|---|---|
| Branche GitHub | `main` | `beta` |
| Hébergement | GitHub Pages ([deploy.yml](.github/workflows/deploy.yml)) | Vercel, projet `ecodiet_app` ([scripts/vercel_build.sh](scripts/vercel_build.sh)) |
| Adresse | https://ecodiet.github.io/ecodiet_web/ | https://ecodiet-beta.vercel.app/ |
| Projet Supabase | `pugsudoddjlmiyzjdcxq` (Irlande) | `ecodiet-beta`, `acmiombeweljucnhbjts` (Paris) |
| Inscriptions | ouvertes | **fermées** : seuls les comptes créés à la main peuvent se connecter |

## Travailler sur la bêta

1. **Le code** se modifie sur la branche `beta`. Chaque envoi (`git push`) sur `beta` recompile le site bêta en quelques minutes. Les autres branches ne déclenchent rien sur Vercel.
2. **La base** se modifie, comme toujours, par une nouvelle migration dans [supabase/migrations](supabase/migrations) (voir [supabase/README.md](supabase/README.md)). On l'applique **d'abord et seulement** sur la bêta :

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

- **les migrations** de [supabase/migrations](supabase/migrations) ;
- **le catalogue** : les 14 tables `dim_*` et `fact_*`, 300 recettes, mêmes nombres de lignes que le projet public ;
- **les 299 photos** utilisées par les recettes, sous le même nom, dans le bucket `recettes` (cache navigateur de 30 jours) ;
- **le quiz de démonstration** ([supabase/quiz/demo.sql](supabase/quiz/demo.sql)), comme sur le site public.

Aucun compte ni aucune donnée d'utilisateur n'a été copié.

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
| Settings > Environment Variables (Production) | `DATA_PROVIDER=supabase` ; `SUPABASE_URL=https://acmiombeweljucnhbjts.supabase.co` ; `SUPABASE_ANON_KEY` = clé publique (`sb_publishable_…`) du projet bêta, en type Secret |
| Settings > Domains | `ecodiet-beta.vercel.app`, relié à Production |

Les anciennes variables de l'environnement Preview (qui pointent vers le projet public) ne servent plus, puisque les aperçus ne sont plus compilés.

## Limites du plan gratuit de Supabase

- **Deux projets actifs au plus** par organisation : le projet public et la bêta prennent les deux places.
- **Mise en pause après 7 jours sans activité.** Si personne n'utilise la bêta pendant une semaine, il faut la relancer depuis le tableau de bord (« Restore project ») ; les données sont conservées.
