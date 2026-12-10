-- Recettes publiées par les utilisateurs (bêta).
--
-- Une recette publiée rejoint le catalogue : mêmes tables, mêmes vues, donc l'accueil,
-- la fiche, les filtres, les favoris et les scores (carbone, saison) la traitent comme
-- les autres. Ce qui la distingue : son auteur (auteur_id) et sa date (cree_le).
--
-- L'app n'écrit jamais directement dans le catalogue, qui reste en lecture seule pour
-- anon et authenticated. Elle passe par publier_recette() et supprimer_recette(), qui
-- vérifient chaque champ et n'agissent que pour la personne connectée.
-- La photo s'envoie avant, dans le bucket `recettes`, sous utilisateurs/<son id>/.

-- 1. Auteur et date de publication. Les recettes du catalogue d'origine n'ont pas
--    d'auteur. Supprimer un compte supprime ses recettes (et, en cascade, leurs liens).
alter table public.fact_recette_base
  add column auteur_id uuid references auth.users (id) on delete cascade,
  add column cree_le timestamptz not null default now();

create index fact_recette_base_auteur_idx
  on public.fact_recette_base (auteur_id, cree_le desc)
  where auteur_id is not null;

-- 2. Lignes d'ingrédients écrites par les utilisateurs (« 200 g de farine ») : numérotées
--    à partir de 1 000 001, loin des identifiants du catalogue importé.
create sequence public.dim_ingredient_utilisateur_seq start with 1000001;
revoke all on sequence public.dim_ingredient_utilisateur_seq from public, anon, authenticated;

-- 3. Photos : chaque personne connectée peut envoyer, lire (pour la supprimer) et
--    supprimer des fichiers dans son seul dossier utilisateurs/<son id>/. La lecture
--    publique des photos, par leur adresse, ne change pas.
--    Le bucket n'accepte que des images, de 5 Mo au plus (l'app les réduit avant).
update storage.buckets
   set file_size_limit = 5 * 1024 * 1024,
       allowed_mime_types = array['image/jpeg', 'image/png', 'image/webp']
 where id = 'recettes';

create policy "recettes : envoyer dans son dossier"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'recettes'
    and (storage.foldername(name))[1] = 'utilisateurs'
    and (storage.foldername(name))[2] = (select auth.uid())::text
  );

create policy "recettes : voir son dossier"
  on storage.objects for select to authenticated
  using (
    bucket_id = 'recettes'
    and (storage.foldername(name))[1] = 'utilisateurs'
    and (storage.foldername(name))[2] = (select auth.uid())::text
  );

create policy "recettes : supprimer dans son dossier"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'recettes'
    and (storage.foldername(name))[1] = 'utilisateurs'
    and (storage.foldername(name))[2] = (select auth.uid())::text
  );

-- 4. Publier une recette. Renvoie son identifiant ('u' suivi de 32 caractères).
--    Les messages d'erreur sont en français : l'app les affiche tels quels.
create or replace function public.publier_recette(
  p_titre text,
  p_photo text,
  p_duree_minute integer,
  p_type_plat_id integer,
  p_regime_id integer,
  p_ingredients text[],
  p_etapes text[],
  p_allergenes integer[] default '{}',
  p_occasions integer[] default '{}'
)
returns text
language plpgsql
security definer set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_id text;
  v_titre text := btrim(regexp_replace(coalesce(p_titre, ''), '\s+', ' ', 'g'));
  v_lignes text[] := '{}';
  v_etapes text[] := '{}';
  v_texte text;
  v_ingredient_id integer;
begin
  if v_uid is null then
    raise exception 'Connecte-toi pour publier une recette.' using errcode = '42501';
  end if;

  if char_length(v_titre) not between 3 and 120 then
    raise exception 'Le titre doit faire entre 3 et 120 caractères.' using errcode = '22023';
  end if;

  if p_photo is null
     or p_photo !~ ('^utilisateurs/' || v_uid::text || '/[A-Za-z0-9_-]+\.(jpg|jpeg|png|webp)$')
     or not exists (select 1 from storage.objects o
                     where o.bucket_id = 'recettes' and o.name = p_photo) then
    raise exception 'Ajoute une photo de ta recette.' using errcode = '22023';
  end if;

  if p_duree_minute is null or p_duree_minute not between 1 and 1440 then
    raise exception 'La durée doit être comprise entre 1 minute et 24 heures.' using errcode = '22023';
  end if;

  if not exists (select 1 from public.dim_type_plat where type_plat_id = p_type_plat_id) then
    raise exception 'Choisis le type de plat.' using errcode = '22023';
  end if;

  if not exists (select 1 from public.dim_regime where regime_id = p_regime_id) then
    raise exception 'Choisis le régime de la recette.' using errcode = '22023';
  end if;

  -- Ingrédients : espaces nettoyés, lignes vides et doublons retirés, ordre gardé.
  foreach v_texte in array coalesce(p_ingredients, '{}') loop
    v_texte := btrim(regexp_replace(coalesce(v_texte, ''), '\s+', ' ', 'g'));
    continue when v_texte = '';
    if char_length(v_texte) > 120 then
      raise exception 'Une ligne d''ingrédient dépasse 120 caractères.' using errcode = '22023';
    end if;
    if not exists (select 1 from unnest(v_lignes) l where lower(l) = lower(v_texte)) then
      v_lignes := v_lignes || v_texte;
    end if;
  end loop;
  if cardinality(v_lignes) not between 1 and 40 then
    raise exception 'Une recette compte entre 1 et 40 ingrédients.' using errcode = '22023';
  end if;

  -- Étapes : une par ligne, sans retour à la ligne à l'intérieur.
  foreach v_texte in array coalesce(p_etapes, '{}') loop
    v_texte := btrim(regexp_replace(coalesce(v_texte, ''), '\s+', ' ', 'g'));
    continue when v_texte = '';
    if char_length(v_texte) > 1000 then
      raise exception 'Une étape dépasse 1 000 caractères.' using errcode = '22023';
    end if;
    v_etapes := v_etapes || v_texte;
  end loop;
  if cardinality(v_etapes) not between 1 and 30 then
    raise exception 'Une recette compte entre 1 et 30 étapes.' using errcode = '22023';
  end if;

  -- Garde-fou contre les envois en rafale.
  if (select count(*) from public.fact_recette_base
       where auteur_id = v_uid and cree_le > now() - interval '1 day') >= 20 then
    raise exception 'Tu as publié 20 recettes aujourd''hui : réessaie demain.' using errcode = '54000';
  end if;

  v_id := 'u' || replace(gen_random_uuid()::text, '-', '');

  -- « Étape 1 … » en tête de chaque ligne : c'est le format que lit l'app
  -- (parseInstructions), et il protège une étape qui commencerait par « Préparation ».
  insert into public.fact_recette_base
    (recette_id, titre, photo, etapes, duree_minute, temps_bin_id, auteur_id)
  values (
    v_id, v_titre, p_photo,
    (select string_agg('Étape ' || n || ' ' || e, E'\n' order by n)
       from unnest(v_etapes) with ordinality as t(e, n)),
    p_duree_minute,
    (select temps_bin_id from public.dim_temps_bin
      where p_duree_minute between min_minutes and max_minutes
      order by temps_bin_id limit 1),
    v_uid
  );

  -- Chaque ligne réutilise une ligne identique du catalogue, ou en crée une.
  foreach v_texte in array v_lignes loop
    select ingredient_id into v_ingredient_id
      from public.dim_ingredient
     where nom_ingredient = v_texte
     order by ingredient_id
     limit 1;
    if v_ingredient_id is null then
      v_ingredient_id := nextval('public.dim_ingredient_utilisateur_seq');
      insert into public.dim_ingredient (ingredient_id, nom_ingredient)
      values (v_ingredient_id, v_texte);
    end if;
    insert into public.fact_ingredients_recette (recette_id, ingredient_id)
    values (v_id, v_ingredient_id)
    on conflict do nothing;
  end loop;

  insert into public.fact_recette_type_plat (recette_id, type_plat_id)
  values (v_id, p_type_plat_id);

  insert into public.fact_recette_regime (recette_id, regime_id)
  values (v_id, p_regime_id);

  insert into public.fact_recette_allergene (recette_id, allergene_id)
  select distinct v_id, a
    from unnest(coalesce(p_allergenes, '{}')) as a
   where a is not null;

  insert into public.fact_recette_occasion (recette_id, occasion_id)
  select distinct v_id, o
    from unnest(coalesce(p_occasions, '{}')) as o
   where o is not null;

  return v_id;
end;
$$;

-- 5. Supprimer une de ses recettes. Les liens (ingrédients, favoris des autres,
--    dossiers…) partent en cascade. La photo se supprime à part, par l'app.
create or replace function public.supprimer_recette(p_recette_id text)
returns void
language plpgsql
security definer set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'Connecte-toi pour supprimer une recette.' using errcode = '42501';
  end if;
  delete from public.fact_recette_base
   where recette_id = p_recette_id
     and auteur_id = auth.uid();
  if not found then
    raise exception 'Recette introuvable, ou publiée par quelqu''un d''autre.' using errcode = '42501';
  end if;
end;
$$;

revoke all on function public.publier_recette(text, text, integer, integer, integer, text[], text[], integer[], integer[]) from public, anon;
grant execute on function public.publier_recette(text, text, integer, integer, integer, text[], text[], integer[], integer[]) to authenticated;
revoke all on function public.supprimer_recette(text) from public, anon;
grant execute on function public.supprimer_recette(text) to authenticated;

-- 6. Les deux vues du catalogue exposent l'auteur et la date, en dernières colonnes
--    (create or replace view n'accepte d'ajouter des colonnes qu'à la fin).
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
  r.cree_le
from public.fact_recette_base r;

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
  r.cree_le
from public.fact_recette_base r;
