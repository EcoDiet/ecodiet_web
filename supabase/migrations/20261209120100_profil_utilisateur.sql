-- Profil de l'utilisateur : pseudo, objectif, régime, allergies, et les mesures que demande
-- le formulaire d'inscription (genre, date de naissance, taille, poids, poids visé), comme
-- dans dim_utilisateur de BigQuery.
-- L'app manipule des codes ('vegetarian', 'gluten'…) : on les stocke tels quels, plus
-- simple que de les convertir vers user_regime et user_allergene, qui utilisent des identifiants.

alter table public.utilisateurs
  add column pseudo text,
  add column objectif text,
  add column regime text,
  add column allergies text[] not null default '{}',
  add column genre text,
  add column date_naissance date,
  add column taille_cm integer,
  add column poids_kg numeric,
  add column poids_cible_kg numeric;

-- Un pseudo n'appartient qu'à une personne, sans tenir compte des majuscules.
create unique index utilisateurs_pseudo_unique on public.utilisateurs (lower(pseudo));

-- Crée la ligne utilisateurs à l'inscription, à partir des informations envoyées avec
-- le compte (options.data de signUp dans l'app).
-- Les allergies sont acceptées en liste (["gluten","lactose"]) ou en chaîne séparée par
-- des virgules ("gluten,lactose"), le format qu'envoie aujourd'hui create_account_page.dart.
-- Si le pseudo est déjà pris, l'inscription échoue : l'app le vérifie avant avec
-- pseudo_disponible().
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer set search_path = ''
as $$
begin
  insert into public.utilisateurs
    (user_id, email, nom, prenom, pseudo, objectif, regime, allergies,
     genre, date_naissance, taille_cm, poids_kg, poids_cible_kg)
  values (
    new.id,
    new.email,
    new.raw_user_meta_data ->> 'nom',
    new.raw_user_meta_data ->> 'prenom',
    nullif(trim(new.raw_user_meta_data ->> 'pseudo'), ''),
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
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Vérifie qu'un pseudo est libre avant l'inscription. Avec la RLS, un visiteur ne peut pas
-- lire la table utilisateurs : cette fonction répond seulement par oui ou non.
create or replace function public.pseudo_disponible(p_pseudo text)
returns boolean
language sql
stable
security definer set search_path = ''
as $$
  select not exists (
    select 1 from public.utilisateurs where lower(pseudo) = lower(trim(p_pseudo))
  );
$$;

grant execute on function public.pseudo_disponible(text) to anon, authenticated;
