-- Bucket public pour les photos des recettes, qui quittent le bucket Google de Dataiku.
-- Public : chaque photo se lit par son adresse publique, sans règle supplémentaire.
-- Aucune règle d'écriture : les photos s'envoient avec la clé service_role (script d'import,
-- jamais dans l'app ni dans Git) ou depuis le tableau de bord.
-- Adresse d'une photo : <SUPABASE_URL>/storage/v1/object/public/recettes/<fichier>

insert into storage.buckets (id, name, public)
values ('recettes', 'recettes', true)
on conflict (id) do nothing;
