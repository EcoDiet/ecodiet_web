-- Catalogue : une ligne par recette, avec les mêmes champs que /catalog/previews de
-- server/auth. L'app peut ainsi réutiliser la lecture de _fetchCatalog() et charger tout
-- le catalogue en une seule requête.
-- security_invoker : la vue applique les droits et la RLS de la personne qui la lit.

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
         where f.recette_id = r.recette_id) as occasions
from public.fact_recette_base r;

revoke all on public.v_recette_preview from anon, authenticated;
grant select on public.v_recette_preview to anon, authenticated;
