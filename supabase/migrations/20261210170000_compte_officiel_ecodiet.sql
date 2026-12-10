-- Compte officiel « ecodiet » : les recettes du catalogue d'origine lui sont
-- attribuées, pour les distinguer de celles que publieront les membres.
--
-- Prérequis, sur chaque projet Supabase (bêta, production) : un développeur a
-- créé le compte depuis le site et choisi le pseudo « ecodiet » dans son
-- profil. Sans lui, la migration s'arrête sans rien changer.
--
-- Ce qui change :
--   1. profils.officiel marque le compte ; seule une migration peut le poser
--      (definir_profil ne touche pas cette colonne, et aucune politique ne
--      permet d'écrire dans profils).
--   2. Les recettes sans auteur passent au compte officiel.
--   3. Les vues exposent auteur_officiel (recettes) et officiel (profil), en
--      dernières colonnes : l'app ne compte pas ces recettes comme celles des
--      membres.
--   4. Supprimer le compte officiel supprimerait en cascade tout le catalogue
--      (fact_recette_base.auteur_id ... on delete cascade) : un déclencheur
--      l'interdit. Une recette officielle reste supprimable une par une par le
--      compte officiel lui-même.

-- 1. Marque « compte officiel » ---------------------------------------------
alter table public.profils
  add column officiel boolean not null default false;

-- 2. Attribution du catalogue -----------------------------------------------
do $$
declare
  v_id uuid;
begin
  select user_id into v_id
    from public.profils
   where lower(pseudo) = 'ecodiet';
  if v_id is null then
    raise exception 'Compte officiel introuvable : crée d''abord sur ce site un compte avec le pseudo « ecodiet », puis relance la migration.';
  end if;

  update public.profils set officiel = true where user_id = v_id;

  update public.fact_recette_base
     set auteur_id = v_id
   where auteur_id is null;
end $$;

-- 3. Vues -------------------------------------------------------------------
create or replace view public.v_profil
with (security_invoker = true) as
select
  p.user_id, p.pseudo, p.bio, p.photo, p.cree_le,
  (select count(*) from public.abonnements a where a.suivi_id = p.user_id)
    as nb_abonnes,
  (select count(*) from public.abonnements a where a.abonne_id = p.user_id)
    as nb_abonnements,
  (select count(*) from public.fact_recette_base r where r.auteur_id = p.user_id)
    as nb_recettes,
  p.officiel
from public.profils p;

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
  p.photo as auteur_photo,
  r.portions,
  case when s.nb_notes > 0
       then round(s.somme_notes::numeric / s.nb_notes, 1) end as note_moyenne,
  coalesce(s.nb_notes, 0) as nb_notes,
  coalesce(s.nb_commentaires, 0) as nb_commentaires,
  coalesce(p.officiel, false) as auteur_officiel
from public.fact_recette_base r
left join public.profils p on p.user_id = r.auteur_id
left join public.recette_stats s on s.recette_id = r.recette_id;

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
  p.photo as auteur_photo,
  r.portions,
  case when s.nb_notes > 0
       then round(s.somme_notes::numeric / s.nb_notes, 1) end as note_moyenne,
  coalesce(s.nb_notes, 0) as nb_notes,
  coalesce(s.nb_commentaires, 0) as nb_commentaires,
  coalesce(p.officiel, false) as auteur_officiel
from public.fact_recette_base r
left join public.profils p on p.user_id = r.auteur_id
left join public.recette_stats s on s.recette_id = r.recette_id;

-- 4. Le catalogue ne disparaît pas avec le compte ----------------------------
-- Supprimer un compte (auth.users) supprime en cascade son profil ET ses
-- recettes, dans un ordre que Postgres ne garantit pas. Le profil officiel
-- refuse d'être supprimé : l'erreur annule toute l'opération, recettes
-- comprises. Pour supprimer un jour ce compte, une migration doit d'abord
-- passer profils.officiel à false.
create function public.proteger_compte_officiel()
returns trigger
language plpgsql
security definer set search_path = ''
as $$
begin
  if old.officiel then
    raise exception 'Le compte officiel porte les recettes du catalogue : il ne peut pas être supprimé.'
      using errcode = '42501';
  end if;
  return old;
end;
$$;

revoke all on function public.proteger_compte_officiel() from public, anon, authenticated;

create trigger proteger_compte_officiel
  before delete on public.profils
  for each row execute function public.proteger_compte_officiel();
