-- Notes et commentaires des recettes (bêta : réseau social des recettes).
--
-- Notes : une par compte et par recette, de 1 à 5 étoiles, données par
-- noter_recette(). Chaque note reste privée (on ne lit que la sienne) ; tout le
-- monde voit la moyenne et le nombre de notes, tenus à jour par des
-- déclencheurs dans recette_stats. On ne note pas sa propre recette.
--
-- Commentaires : publics, signés du pseudo. On les écrit par commenter(), qui
-- nettoie le texte et limite les envois en rafale. Un commentaire peut être
-- supprimé par son auteur, et par l'auteur de la recette (qui modère sa page).
--
-- Signalements : un par compte et par commentaire, par signaler_commentaire().
-- Au troisième, le commentaire est masqué : il reste en base pour être relu
-- (voir BETA.md), mais l'API ne le montre plus qu'à son auteur.

-- 1. Compteurs par recette ---------------------------------------------------
create table public.recette_stats (
  recette_id text primary key
    references public.fact_recette_base (recette_id) on delete cascade,
  nb_notes integer not null default 0 check (nb_notes >= 0),
  somme_notes integer not null default 0 check (somme_notes >= 0),
  nb_commentaires integer not null default 0 check (nb_commentaires >= 0)
);

alter table public.recette_stats enable row level security;
create policy "compteurs lisibles par tous" on public.recette_stats
  for select to anon, authenticated using (true);
-- Écrits seulement par les déclencheurs ci-dessous.
revoke all on public.recette_stats from anon, authenticated;
grant select on public.recette_stats to anon, authenticated;

-- 2. Notes -------------------------------------------------------------------
create table public.notes_recette (
  recette_id text not null
    references public.fact_recette_base (recette_id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  note smallint not null check (note between 1 and 5),
  cree_le timestamptz not null default now(),
  modifie_le timestamptz not null default now(),
  primary key (recette_id, user_id)
);

-- Suppression d'un compte : retrouver ses notes sans parcourir toute la table.
create index notes_recette_user_idx on public.notes_recette (user_id);

alter table public.notes_recette enable row level security;
create policy "lire sa note" on public.notes_recette
  for select to authenticated using (user_id = (select auth.uid()));
-- Lecture de sa note seulement : l'écriture passe par noter_recette().
revoke all on public.notes_recette from anon, authenticated;
grant select on public.notes_recette to authenticated;

create function public.noter_recette(p_recette_id text, p_note integer)
returns void
language plpgsql
security definer set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_auteur uuid;
begin
  if v_uid is null then
    raise exception 'Connecte-toi pour noter une recette.' using errcode = '42501';
  end if;

  select auteur_id into v_auteur
    from public.fact_recette_base where recette_id = p_recette_id;
  if not found then
    raise exception 'Recette introuvable.' using errcode = '22023';
  end if;
  if v_auteur = v_uid then
    raise exception 'Tu ne peux pas noter ta propre recette.' using errcode = '42501';
  end if;

  -- Sans note : on retire la sienne.
  if p_note is null then
    delete from public.notes_recette
     where recette_id = p_recette_id and user_id = v_uid;
    return;
  end if;
  if p_note not between 1 and 5 then
    raise exception 'Une note va de 1 à 5 étoiles.' using errcode = '22023';
  end if;

  insert into public.notes_recette (recette_id, user_id, note)
  values (p_recette_id, v_uid, p_note)
  on conflict (recette_id, user_id)
  do update set note = excluded.note, modifie_le = now()
  where public.notes_recette.note <> excluded.note;
end;
$$;

revoke all on function public.noter_recette(text, integer) from public, anon;
grant execute on function public.noter_recette(text, integer) to authenticated;

create function public.maj_stats_notes()
returns trigger
language plpgsql
security definer set search_path = ''
as $$
begin
  if tg_op in ('UPDATE', 'DELETE') then
    update public.recette_stats
       set nb_notes = nb_notes - 1, somme_notes = somme_notes - old.note
     where recette_id = old.recette_id;
  end if;
  if tg_op in ('INSERT', 'UPDATE') then
    insert into public.recette_stats (recette_id, nb_notes, somme_notes)
    values (new.recette_id, 1, new.note)
    on conflict (recette_id) do update
      set nb_notes = public.recette_stats.nb_notes + 1,
          somme_notes = public.recette_stats.somme_notes + excluded.somme_notes;
  end if;
  return null;
end;
$$;

revoke all on function public.maj_stats_notes() from public, anon, authenticated;

create trigger notes_recette_stats
  after insert or update of note or delete on public.notes_recette
  for each row execute function public.maj_stats_notes();

-- 3. Commentaires ------------------------------------------------------------
create table public.commentaires (
  commentaire_id bigint generated always as identity primary key,
  recette_id text not null
    references public.fact_recette_base (recette_id) on delete cascade,
  -- Il faut un profil (pseudo) pour commenter : la clé étrangère le garantit.
  auteur_id uuid not null references public.profils (user_id) on delete cascade,
  texte text not null check (char_length(texte) between 1 and 1000),
  cree_le timestamptz not null default now(),
  -- Vrai après trois signalements.
  masque boolean not null default false
);

create index commentaires_recette_idx on public.commentaires (recette_id, cree_le desc);
create index commentaires_auteur_idx on public.commentaires (auteur_id, cree_le desc);

alter table public.commentaires enable row level security;
create policy "commentaires visibles" on public.commentaires
  for select to anon, authenticated
  using (not masque or auteur_id = (select auth.uid()));
create policy "supprimer un commentaire" on public.commentaires
  for delete to authenticated
  using (
    auteur_id = (select auth.uid())
    or exists (select 1 from public.fact_recette_base r
                where r.recette_id = commentaires.recette_id
                  and r.auteur_id = (select auth.uid()))
  );
-- Écriture par commenter() ; suppression directe, selon la règle ci-dessus.
revoke all on public.commentaires from anon, authenticated;
grant select on public.commentaires to anon, authenticated;
grant delete on public.commentaires to authenticated;

create function public.commenter(p_recette_id text, p_texte text)
returns bigint
language plpgsql
security definer set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  -- Espaces nettoyés ligne par ligne, une ligne vide au plus à la suite.
  v_texte text := btrim(regexp_replace(regexp_replace(regexp_replace(
    replace(coalesce(p_texte, ''), E'\r', ''),
    '[ \t]+', ' ', 'g'),
    E' ?\n ?', E'\n', 'g'),
    E'\n{3,}', E'\n\n', 'g'), E' \n');
  v_id bigint;
begin
  if v_uid is null then
    raise exception 'Connecte-toi pour commenter.' using errcode = '42501';
  end if;
  if not exists (select 1 from public.profils where user_id = v_uid) then
    raise exception 'Choisis un pseudo pour commenter.' using errcode = '42501';
  end if;
  if not exists (select 1 from public.fact_recette_base where recette_id = p_recette_id) then
    raise exception 'Recette introuvable.' using errcode = '22023';
  end if;
  if v_texte = '' then
    raise exception 'Écris ton commentaire.' using errcode = '22023';
  end if;
  if char_length(v_texte) > 1000 then
    raise exception 'Un commentaire fait 1 000 caractères au plus.' using errcode = '22023';
  end if;

  -- Garde-fou contre les envois en rafale.
  if (select count(*) from public.commentaires
       where auteur_id = v_uid and cree_le > now() - interval '1 hour') >= 30 then
    raise exception 'Tu as écrit 30 commentaires en une heure : fais une pause.' using errcode = '54000';
  end if;

  insert into public.commentaires (recette_id, auteur_id, texte)
  values (p_recette_id, v_uid, v_texte)
  returning commentaire_id into v_id;
  return v_id;
end;
$$;

revoke all on function public.commenter(text, text) from public, anon;
grant execute on function public.commenter(text, text) to authenticated;

-- Nombre de commentaires visibles.
create function public.maj_stats_commentaires()
returns trigger
language plpgsql
security definer set search_path = ''
as $$
declare
  v_delta integer := 0;
  v_recette text;
begin
  if tg_op = 'INSERT' then
    v_recette := new.recette_id;
    v_delta := case when new.masque then 0 else 1 end;
  elsif tg_op = 'DELETE' then
    v_recette := old.recette_id;
    v_delta := case when old.masque then 0 else -1 end;
  else
    v_recette := new.recette_id;
    v_delta := (case when new.masque then 0 else 1 end)
             - (case when old.masque then 0 else 1 end);
  end if;
  if v_delta = 0 then
    return null;
  end if;
  insert into public.recette_stats (recette_id, nb_commentaires)
  values (v_recette, greatest(v_delta, 0))
  on conflict (recette_id) do update
    set nb_commentaires = greatest(public.recette_stats.nb_commentaires + v_delta, 0);
  return null;
end;
$$;

revoke all on function public.maj_stats_commentaires() from public, anon, authenticated;

create trigger commentaires_stats
  after insert or update of masque or delete on public.commentaires
  for each row execute function public.maj_stats_commentaires();

-- 4. Signalements ------------------------------------------------------------
create table public.signalements (
  commentaire_id bigint not null
    references public.commentaires (commentaire_id) on delete cascade,
  signaleur_id uuid not null references auth.users (id) on delete cascade,
  motif text not null
    check (motif in ('spam', 'propos_blessants', 'hors_sujet', 'autre')),
  cree_le timestamptz not null default now(),
  primary key (commentaire_id, signaleur_id)
);

create index signalements_signaleur_idx on public.signalements (signaleur_id);

alter table public.signalements enable row level security;
-- Chacun voit ses propres signalements (pour afficher « Signalé »).
create policy "lire ses signalements" on public.signalements
  for select to authenticated using (signaleur_id = (select auth.uid()));
revoke all on public.signalements from anon, authenticated;
grant select on public.signalements to authenticated;

create function public.signaler_commentaire(p_commentaire_id bigint, p_motif text)
returns void
language plpgsql
security definer set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_auteur uuid;
  v_masque boolean;
begin
  if v_uid is null then
    raise exception 'Connecte-toi pour signaler un commentaire.' using errcode = '42501';
  end if;
  if p_motif is null
     or p_motif not in ('spam', 'propos_blessants', 'hors_sujet', 'autre') then
    raise exception 'Choisis un motif.' using errcode = '22023';
  end if;

  select auteur_id, masque into v_auteur, v_masque
    from public.commentaires where commentaire_id = p_commentaire_id;
  if not found or v_masque then
    raise exception 'Commentaire introuvable.' using errcode = '22023';
  end if;
  if v_auteur = v_uid then
    raise exception 'Tu ne peux pas signaler ton propre commentaire.' using errcode = '42501';
  end if;

  insert into public.signalements (commentaire_id, signaleur_id, motif)
  values (p_commentaire_id, v_uid, p_motif)
  on conflict do nothing;

  if (select count(*) from public.signalements
       where commentaire_id = p_commentaire_id) >= 3 then
    update public.commentaires set masque = true
     where commentaire_id = p_commentaire_id;
  end if;
end;
$$;

revoke all on function public.signaler_commentaire(bigint, text) from public, anon;
grant execute on function public.signaler_commentaire(bigint, text) to authenticated;

-- 5. Moyenne et compteurs dans les vues du catalogue, en dernières colonnes ----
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
  coalesce(s.nb_commentaires, 0) as nb_commentaires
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
  coalesce(s.nb_commentaires, 0) as nb_commentaires
from public.fact_recette_base r
left join public.profils p on p.user_id = r.auteur_id
left join public.recette_stats s on s.recette_id = r.recette_id;
