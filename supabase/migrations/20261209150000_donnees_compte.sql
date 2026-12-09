-- Données du compte : favoris, dossiers, préférences et nom modifiés dans
-- l'app, en un seul document JSON par personne (même format que /me/state de
-- server/auth). L'app les garde sur l'appareil, ce qui lui permet de marcher
-- hors connexion, et en envoie une copie ici après chaque modification : on
-- les retrouve en se connectant depuis un autre appareil.

create table public.user_state (
  user_id uuid primary key default auth.uid()
    references auth.users (id) on delete cascade,
  state jsonb not null default '{}'::jsonb
    check (jsonb_typeof(state) = 'object')
    -- Garde-fou : quelques kilo-octets suffisent largement.
    check (pg_column_size(state) < 262144),
  updated_at timestamptz not null default now()
);

-- Date de dernière modification posée par la base, pas par l'app.
create function public.user_state_touch()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

create trigger user_state_touch
  before insert or update on public.user_state
  for each row execute function public.user_state_touch();

-- Chacun ne voit et ne modifie que son propre document.
alter table public.user_state enable row level security;

create policy "own state" on public.user_state
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- Pas de suppression par l'API : le document disparaît avec le compte.
revoke all on public.user_state from anon, authenticated;
grant select, insert, update on public.user_state to authenticated;
