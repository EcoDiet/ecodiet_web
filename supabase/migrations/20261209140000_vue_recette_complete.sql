-- Fiche complète d'une recette, au format de /catalog/recettes/:id de server/auth :
-- l'app la lit avec le même code (_recetteCompleteFromBridgeMap), en une seule requête.
-- Les listes sont des tableaux JSON d'objets {identifiant, libellé}, triés par libellé.
-- security_invoker : la vue applique les droits et la RLS de la personne qui la lit.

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
    limit 1) as type_plat
from public.fact_recette_base r;

revoke all on public.v_recette_complete from anon, authenticated;
grant select on public.v_recette_complete to anon, authenticated;
