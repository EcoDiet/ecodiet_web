-- Suite au conseiller de sécurité de Supabase (9 décembre 2026).

-- handle_new_user() ne sert qu'au déclencheur d'inscription : personne ne doit pouvoir
-- l'appeler par l'API. Un déclencheur ne vérifie pas ce droit quand il s'exécute :
-- l'inscription continue de fonctionner.
revoke execute on function public.handle_new_user() from public, anon, authenticated;

-- pseudo_disponible() reste appelable par les visiteurs : c'est voulu, l'app vérifie le
-- pseudo avant l'inscription, et la fonction ne renvoie que oui ou non. On retire seulement
-- le droit donné par défaut à tout le monde (PUBLIC), pour ne garder que les rôles de l'API.
-- Le conseiller continuera de la signaler : avertissement accepté.
revoke execute on function public.pseudo_disponible(text) from public;
grant execute on function public.pseudo_disponible(text) to anon, authenticated;

-- rls_auto_enable() est créée par Supabase quand l'option « RLS automatique » est cochée.
-- Ce n'est pas une fonction de ce projet : on n'y touche pas. Elle ne peut pas s'exécuter
-- par un appel direct (c'est une fonction de déclencheur d'événement).
