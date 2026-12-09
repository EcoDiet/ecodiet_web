-- Un vote = une personne, une recette, un instant. L'app renvoie tous ses
-- votes à chaque synchronisation (elle les garde sur l'appareil tant que le
-- serveur ne les a pas reçus) : grâce à cet index unique, un vote déjà
-- enregistré est ignoré au lieu d'être recopié (upsert « ignore-duplicates »).
-- Un nouveau vote sur la même recette a un autre instant : il est ajouté, et
-- v_user_swipe_courant ne garde que le plus récent.

create unique index user_swipe_vote_unique
  on public.user_swipe (user_id, recette_id, voted_at);

-- Remplacé par l'index unique, qui couvre les mêmes recherches.
drop index public.idx_user_swipe_user_recette;
