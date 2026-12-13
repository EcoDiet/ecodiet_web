# Bêta d'EcoDiet

La bêta sert à construire et essayer les nouvelles fonctions avec quelques testeurs, **sans toucher au site public**. Elle a sa propre branche, son propre site et sa propre base.

| | Site public | Bêta |
|---|---|---|
| Branche GitHub | `main` | `beta` |
| Hébergement | GitHub Pages ([deploy.yml](../.github/workflows/deploy.yml)) | Vercel, projet `ecodiet_app` ([scripts/vercel_build.sh](../scripts/vercel_build.sh)) |
| Adresse | https://ecodiet.github.io/ecodiet_web/ | https://ecodiet-beta.vercel.app/ |
| Projet Supabase | `pugsudoddjlmiyzjdcxq` (Irlande) | `ecodiet-beta`, `acmiombeweljucnhbjts` (Paris) |
| Inscriptions | ouvertes | **fermées** : seuls les comptes créés à la main peuvent se connecter |

La liste des fonctions faites et à venir est dans [ROADMAP.md](ROADMAP.md#fonctions).

## Travailler sur la bêta

1. **Le code** se modifie sur la branche `beta`. Chaque envoi (`git push`) sur `beta` contrôle la mise en forme, lance l'analyse et les tests, puis recompile le site bêta en quelques minutes. Si une étape échoue, rien n'est publié et la version précédente reste en ligne : le détail est dans le journal de compilation Vercel. Les autres branches ne déclenchent rien sur Vercel.
2. **La base** se modifie, comme toujours, par une nouvelle migration. On l'applique **d'abord et seulement** à la bêta : commande et précautions dans [supabase/README.md](../supabase/README.md). Ne pas l'appliquer au projet public tant que le code qui s'en sert n'est pas sur `main`.
3. **Récupérer une correction faite sur `main`** : sur la branche `beta`, `git merge main`.
4. **Passer une fonction de la bêta au site public** : une pull request de `beta` (ou d'une branche partie de `beta`) vers `main`, puis, au moment de la fusion, appliquer les nouvelles migrations au projet public.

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

Ils ne sont pas dans le code : à refaire à la main si un projet est recréé. Les noter ici à chaque changement.

**Supabase, projet public `pugsudoddjlmiyzjdcxq`**

État noté le 9 décembre 2026, **à vérifier en ligne** :

| Où | Réglage |
|---|---|
| Création du projet, Data access | Data API activée ; droits automatiques sur les nouvelles tables : **non** (les migrations les donnent) ; RLS automatique sur les nouvelles tables : **oui** |
| Authentication > URL Configuration | Site URL `https://ecodiet.github.io/ecodiet_web/` ; Redirect URLs `https://ecodiet.github.io/ecodiet_web/**`, `http://localhost:8099/**` et `https://*-cc1337xs-projects.vercel.app/**` (anciens aperçus Vercel, à retirer s'ils ne servent plus) |
| Authentication > Sign In / Providers | Inscriptions ouvertes |

**Supabase, projet `ecodiet-beta`**

| Où | Réglage |
|---|---|
| Authentication > Sign In / Providers | « Allow new users to sign up » désactivé ; « Confirm email » activé |
| Authentication > URL Configuration | Site URL `https://ecodiet-beta.vercel.app/` ; Redirect URLs `https://ecodiet-beta.vercel.app/**` et `http://localhost:8099/**` |

**E-mails et mots de passe, réglages à faire ou à vérifier en ligne**

| Où | Réglage |
|---|---|
| Authentication > Emails > SMTP Settings | Notre propre serveur d'envoi. Sans lui, Supabase envoie au plus 2 e-mails par heure pour tout le projet, et ses modèles ne sont pas modifiables. Pas encore réglé sur le projet public le 9 décembre 2026 |
| Authentication > Rate Limits | Avec notre serveur d'envoi, la limite passe à 30 e-mails par heure, réglable |
| Authentication > Emails > Templates > « Reset password » | Remplacer le lien `{{ .ConfirmationURL }}` par `{{ .RedirectTo }}#/reset_password?token={{ .TokenHash }}`. Sans cela, le lien « mot de passe oublié » n'ouvre pas la bonne page. Possible seulement après le SMTP |
| Authentication, mots de passe | Minimum 8 caractères, comme dans l'app |

**Vercel, projet `ecodiet_app`**

| Où | Réglage |
|---|---|
| Settings > Environments > Production | Branche `beta` |
| Settings > Build and Deployment | Install Command `bash scripts/vercel_build.sh install` ; Build Command `bash scripts/vercel_build.sh build` ; Output Directory `build/web` ; Ignored Build Step « Only build production » |
| Settings > Environment Variables (Production) | `SUPABASE_URL=https://acmiombeweljucnhbjts.supabase.co` ; `SUPABASE_ANON_KEY` = clé publique (`sb_publishable_…`) du projet bêta, en type Secret |
| Settings > Domains | `ecodiet-beta.vercel.app`, relié à Production |

Les anciennes variables de l'environnement Preview (qui pointent vers le projet public) ne servent plus, puisque les aperçus ne sont plus compilés.

**GitHub, site public** : les secrets `SUPABASE_URL` et `SUPABASE_ANON_KEY` (clé publique) du projet public, lus par [deploy.yml](../.github/workflows/deploy.yml).

## Limites du plan gratuit de Supabase

- **Deux projets actifs au plus** par organisation : le projet public et la bêta prennent les deux places.
- **Mise en pause après 7 jours sans activité.** Si personne n'utilise la bêta pendant une semaine, il faut la relancer depuis le tableau de bord (« Restore project ») ; les données sont conservées.
