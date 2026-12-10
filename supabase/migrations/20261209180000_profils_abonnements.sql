-- Profils publics et abonnements (bêta : réseau social des recettes).
--
-- La table utilisateurs garde les données privées (e-mail, nom, mesures…) :
-- seule la personne elle-même peut la lire. Ce qui doit être vu par les autres
-- (pseudo, bio, photo) va dans une table à part, profils, lisible par tous.
-- On ne l'écrit que par la fonction definir_profil(), qui vérifie chaque champ.
--
-- Abonnements : une ligne par couple (abonné, compte suivi), lisible par tous
-- comme sur les réseaux sociaux. Chacun ne crée et ne supprime que les siennes.

-- 1. Profils publics --------------------------------------------------------

create table public.profils (
  user_id uuid primary key references auth.users (id) on delete cascade,
  -- Lettres sans accent, chiffres, point et tiret bas : utilisable tel quel
  -- dans une mention « @pseudo » ou une adresse.
  pseudo text not null check (pseudo ~ '^[A-Za-z0-9_.]{3,30}$'),
  bio text not null default '' check (char_length(bio) <= 300),
  -- Chemin dans le bucket recettes : utilisateurs/<id>/profil/<nom>.<ext>
  photo text,
  cree_le timestamptz not null default now()
);

-- Un pseudo n'appartient qu'à une personne, sans tenir compte des majuscules.
create unique index profils_pseudo_unique on public.profils (lower(pseudo));

alter table public.profils enable row level security;

create policy "profils lisibles par tous" on public.profils
  for select to anon, authenticated using (true);

-- Lecture seule par l'API : l'écriture passe par definir_profil().
revoke all on public.profils from anon, authenticated;
grant select on public.profils to anon, authenticated;

-- Les comptes qui ont déjà un pseudo au bon format reçoivent leur profil.
-- Les autres (pseudo absent, avec accents ou espaces) le choisiront dans l'app.
insert into public.profils (user_id, pseudo)
select distinct on (lower(trim(u.pseudo))) u.user_id, trim(u.pseudo)
from public.utilisateurs u
where trim(u.pseudo) ~ '^[A-Za-z0-9_.]{3,30}$'
order by lower(trim(u.pseudo)), u.date_creation
on conflict do nothing;

-- 2. Abonnements ------------------------------------------------------------

create table public.abonnements (
  abonne_id uuid not null default auth.uid()
    references public.profils (user_id) on delete cascade,
  suivi_id uuid not null
    references public.profils (user_id) on delete cascade,
  cree_le timestamptz not null default now(),
  primary key (abonne_id, suivi_id),
  check (abonne_id <> suivi_id)
);

-- « Qui suit ce compte ? » (la clé primaire couvre déjà « qui ce compte suit »).
create index abonnements_suivi_idx on public.abonnements (suivi_id, cree_le desc);

alter table public.abonnements enable row level security;

create policy "abonnements lisibles par tous" on public.abonnements
  for select to anon, authenticated using (true);

-- Il faut avoir un profil pour s'abonner : la clé étrangère vers profils le garantit.
create policy "s'abonner" on public.abonnements
  for insert to authenticated
  with check (abonne_id = (select auth.uid()));

create policy "se désabonner" on public.abonnements
  for delete to authenticated
  using (abonne_id = (select auth.uid()));

revoke all on public.abonnements from anon, authenticated;
grant select on public.abonnements to anon, authenticated;
grant insert, delete on public.abonnements to authenticated;

-- 3. Un profil avec ses compteurs, pour la page profil ------------------------

create view public.v_profil
with (security_invoker = true) as
select
  p.user_id, p.pseudo, p.bio, p.photo, p.cree_le,
  (select count(*) from public.abonnements a where a.suivi_id = p.user_id)
    as nb_abonnes,
  (select count(*) from public.abonnements a where a.abonne_id = p.user_id)
    as nb_abonnements,
  (select count(*) from public.fact_recette_base r where r.auteur_id = p.user_id)
    as nb_recettes
from public.profils p;

revoke all on public.v_profil from anon, authenticated;
grant select on public.v_profil to anon, authenticated;

-- 4. Créer ou modifier son profil --------------------------------------------

-- Les messages d'erreur sont affichés tels quels par l'app.
create or replace function public.definir_profil(
  p_pseudo text,
  p_bio text default '',
  p_photo text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_pseudo text := trim(coalesce(p_pseudo, ''));
  v_bio text := trim(coalesce(p_bio, ''));
  v_photo text := nullif(trim(coalesce(p_photo, '')), '');
begin
  if v_uid is null then
    raise exception 'Connecte-toi pour modifier ton profil.';
  end if;
  if v_pseudo !~ '^[A-Za-z0-9_.]{3,30}$' then
    raise exception 'Le pseudo doit faire de 3 à 30 caractères : lettres sans accent, chiffres, point ou tiret bas.';
  end if;
  if char_length(v_bio) > 300 then
    raise exception 'La bio ne doit pas dépasser 300 caractères.';
  end if;
  if v_photo is not null and (
       v_photo !~ ('^utilisateurs/' || v_uid::text || '/profil/[A-Za-z0-9_-]+\.(jpg|jpeg|png|webp)$')
       or not exists (select 1 from storage.objects o
                       where o.bucket_id = 'recettes' and o.name = v_photo)) then
    raise exception 'Photo de profil introuvable : renvoie-la.';
  end if;
  -- Les pseudos donnés à l'inscription restent réservés à leur propriétaire.
  if exists (select 1 from public.profils
              where lower(pseudo) = lower(v_pseudo) and user_id <> v_uid)
     or exists (select 1 from public.utilisateurs
                 where lower(pseudo) = lower(v_pseudo) and user_id <> v_uid) then
    raise exception 'Ce pseudo est déjà pris.';
  end if;

  begin
    insert into public.profils (user_id, pseudo, bio, photo)
    values (v_uid, v_pseudo, v_bio, v_photo)
    on conflict (user_id) do update
      set pseudo = excluded.pseudo, bio = excluded.bio, photo = excluded.photo;
  exception when unique_violation then
    -- Deux personnes ont choisi le même pseudo au même instant.
    raise exception 'Ce pseudo est déjà pris.';
  end;

  -- Garde le pseudo du compte au même niveau, pour que l'ancien se libère.
  update public.utilisateurs set pseudo = v_pseudo where user_id = v_uid;
end;
$$;

revoke all on function public.definir_profil(text, text, text) from public, anon;
grant execute on function public.definir_profil(text, text, text) to authenticated;

-- 5. Inscription : le pseudo choisi crée aussi le profil public ---------------

-- Même fonction qu'avant (20261209120100), plus l'insertion dans profils quand
-- le pseudo est au bon format. Un pseudo déjà pris fait échouer l'inscription,
-- comme avant : l'app le vérifie d'abord avec pseudo_disponible().
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer set search_path = ''
as $$
declare
  v_pseudo text := nullif(trim(new.raw_user_meta_data ->> 'pseudo'), '');
begin
  insert into public.utilisateurs
    (user_id, email, nom, prenom, pseudo, objectif, regime, allergies,
     genre, date_naissance, taille_cm, poids_kg, poids_cible_kg)
  values (
    new.id,
    new.email,
    new.raw_user_meta_data ->> 'nom',
    new.raw_user_meta_data ->> 'prenom',
    v_pseudo,
    new.raw_user_meta_data ->> 'objectif',
    new.raw_user_meta_data ->> 'regime',
    case jsonb_typeof(new.raw_user_meta_data -> 'allergies')
      when 'array' then array(
        select trim(a)
        from jsonb_array_elements_text(new.raw_user_meta_data -> 'allergies') as a
        where trim(a) <> '')
      when 'string' then array(
        select trim(a)
        from unnest(string_to_array(new.raw_user_meta_data ->> 'allergies', ',')) as a
        where trim(a) <> '')
      else '{}'::text[]
    end,
    nullif(new.raw_user_meta_data ->> 'genre', ''),
    nullif(new.raw_user_meta_data ->> 'date_naissance', '')::date,
    round(nullif(new.raw_user_meta_data ->> 'taille_cm', '')::numeric)::integer,
    nullif(new.raw_user_meta_data ->> 'poids_kg', '')::numeric,
    nullif(new.raw_user_meta_data ->> 'poids_cible_kg', '')::numeric
  );
  if v_pseudo ~ '^[A-Za-z0-9_.]{3,30}$' then
    insert into public.profils (user_id, pseudo) values (new.id, v_pseudo);
  end if;
  return new;
end;
$$;

-- Un pseudo est libre s'il n'est ni dans profils, ni réservé dans utilisateurs.
create or replace function public.pseudo_disponible(p_pseudo text)
returns boolean
language sql
stable
security definer set search_path = ''
as $$
  select not exists (
    select 1 from public.utilisateurs where lower(pseudo) = lower(trim(p_pseudo))
  ) and not exists (
    select 1 from public.profils where lower(pseudo) = lower(trim(p_pseudo))
  );
$$;

-- 6. L'auteur dans les vues du catalogue -------------------------------------

-- Pseudo et photo de l'auteur, en dernières colonnes ; null pour les recettes
-- du catalogue d'origine et pour un auteur qui n'a pas encore de profil.
create or replace view public.v_recette_preview
with (security_invoker = true) as
select
  r.recette_id, r.titre, r.photo, r.duree_minute, r.temps_bin_id,
  (select tp.libelle from public.fact_recette_type_plat f
     join public.dim_type_plat tp using (type_plat_id)
    where f.recette_id = r.recette_id limit 1) as type_plat,
  (select rg.libelle from public.fact_recette_regime f
     join public.dim_regime rg using (regime_id)
    where f.recette_id = r.recette_id limit 1) as regime,
  array(select i.nom_ingredient from public.fact_ingredients_recette f
          join public.dim_ingredient i using (ingredient_id)
         where f.recette_id = r.recette_id) as ingredients,
  array(select e.nom_equipement from public.fact_recette_equipement f
          join public.dim_equipement e using (equipement_id)
         where f.recette_id = r.recette_id) as equipements,
  array(select a.libelle from public.fact_recette_allergene f
          join public.dim_allergene a using (allergene_id)
         where f.recette_id = r.recette_id) as allergenes,
  array(select o.libelle from public.fact_recette_occasion f
          join public.dim_occasion o using (occasion_id)
         where f.recette_id = r.recette_id) as occasions,
  r.auteur_id,
  r.cree_le,
  p.pseudo as auteur_pseudo,
  p.photo as auteur_photo
from public.fact_recette_base r
left join public.profils p on p.user_id = r.auteur_id;

create or replace view public.v_recette_complete
with (security_invoker = true) as
select
  r.recette_id, r.titre, r.photo, r.etapes, r.duree_minute, r.temps_bin_id,
  (select jsonb_build_object('temps_bin_id', t.temps_bin_id, 'libelle', t.libelle,
                             'min_minutes', t.min_minutes, 'max_minutes', t.max_minutes)
     from public.dim_temps_bin t
    where t.temps_bin_id = r.temps_bin_id) as temps_bin,
  coalesce((select jsonb_agg(jsonb_build_object('ingredient_id', i.ingredient_id,
                                                'nom_ingredient', i.nom_ingredient)
                             order by i.nom_ingredient)
              from public.fact_ingredients_recette f
              join public.dim_ingredient i using (ingredient_id)
             where f.recette_id = r.recette_id), '[]'::jsonb) as ingredients,
  coalesce((select jsonb_agg(jsonb_build_object('equipement_id', e.equipement_id,
                                                'nom_equipement', e.nom_equipement)
                             order by e.nom_equipement)
              from public.fact_recette_equipement f
              join public.dim_equipement e using (equipement_id)
             where f.recette_id = r.recette_id), '[]'::jsonb) as equipements,
  coalesce((select jsonb_agg(jsonb_build_object('allergene_id', a.allergene_id,
                                                'libelle', a.libelle)
                             order by a.libelle)
              from public.fact_recette_allergene f
              join public.dim_allergene a using (allergene_id)
             where f.recette_id = r.recette_id), '[]'::jsonb) as allergenes,
  coalesce((select jsonb_agg(jsonb_build_object('occasion_id', o.occasion_id,
                                                'libelle', o.libelle)
                             order by o.libelle)
              from public.fact_recette_occasion f
              join public.dim_occasion o using (occasion_id)
             where f.recette_id = r.recette_id), '[]'::jsonb) as occasions,
  (select jsonb_build_object('regime_id', rg.regime_id, 'libelle', rg.libelle)
     from public.fact_recette_regime f
     join public.dim_regime rg using (regime_id)
    where f.recette_id = r.recette_id
    order by rg.regime_id
    limit 1) as regime,
  (select jsonb_build_object('type_plat_id', tp.type_plat_id, 'libelle', tp.libelle)
     from public.fact_recette_type_plat f
     join public.dim_type_plat tp using (type_plat_id)
    where f.recette_id = r.recette_id
    order by tp.type_plat_id
    limit 1) as type_plat,
  r.auteur_id,
  r.cree_le,
  p.pseudo as auteur_pseudo,
  p.photo as auteur_photo
from public.fact_recette_base r
left join public.profils p on p.user_id = r.auteur_id;
