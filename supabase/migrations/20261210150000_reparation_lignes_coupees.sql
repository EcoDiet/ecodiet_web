-- Réparation des lignes d'ingrédients coupées à la virgule décimale lors de
-- l'import du catalogue : « 1 rôti de veau de 1 » et « 5 kg bardé » étaient
-- deux ingrédients, au lieu de « 1 rôti de veau de 1.5 kg bardé ». Le morceau
-- « 5 kg » comptait comme un ingrédient inconnu de 5 kg : ces 9 recettes
-- n'avaient ni score santé ni vitamines, et la fiche affichait deux lignes
-- incompréhensibles.
--
-- Pour chaque recette : la ligne réparée remplace ses morceaux. Recette
-- absente ou déjà réparée (morceaux introuvables) : rien ne change, la
-- migration peut être rejouée. Un morceau n'est supprimé du catalogue que si
-- plus aucune recette ne l'utilise.
do $$
declare
  r record;
  nouvel_id integer;
begin
  for r in
    select * from (values
      -- Rôti de porc : recette savoureuse
      ('b34c74cc98016542fecc4114ee781b2e',
       array['1 rôti de porc de 1', '2 kg environ'],
       '1 rôti de porc de 1.2 kg environ'),
      -- Gratin de courge butternut
      ('a0784844eda3c9d36eb3464f1b7b7b61',
       array['1 courge butternut de 1', '2 kg environ'],
       '1 courge butternut de 1.2 kg environ'),
      -- Cuissot Chevreuil à préparer la veille
      ('03e0af67de3284282dc9cc9a10a9b656',
       array['1 chevreuil de 2', '5 kg', '(désossé', 'c’est mieux)'],
       '1 chevreuil de 2.5 kg (désossé, c’est mieux)'),
      -- Rôti de veau en cocotte aux champignons
      ('2c973dfadd20352e1eb0ab192f8ea0c7',
       array['1 rôti de veau de 1 à 1', '2 kg'],
       '1 rôti de veau de 1 à 1.2 kg'),
      -- Langue de boeuf sauce piquante aux cornichons
      ('fc4798652f9a7f70bd611d396717affb',
       array['1 langue de 1', '5 kg'],
       '1 langue de bœuf de 1.5 kg'),
      -- Poulet rôti et ses pommes de terre
      ('8186eb24352251de60c2e2f433926f2c',
       array['"1 poulet à rôtir denviron 1', '2 kg"'],
       '1 poulet à rôtir d''environ 1.2 kg'),
      -- Rôti de veau au four
      ('443bfbd1656fef18d93b101efc219ecb',
       array['1 rôti de veau de 1', '5 kg bardé'],
       '1 rôti de veau de 1.5 kg bardé'),
      -- Poulet au four simple et savoureux
      ('287485923ab6da9e763c2824ed3a4f0e',
       array['"1 poulet fermier denviron 1', '8 kg"'],
       '1 poulet fermier d''environ 1.8 kg'),
      -- Effiloché de porc par Laurent Mariotte
      ('393b9d2c16c794d064f1dcb78385280d',
       array['1 échine de porc fermier de 1', '8 kg'],
       '1 échine de porc fermier de 1.8 kg')
    ) as t(recette_id, morceaux, ligne)
  loop
    if (select count(*)
          from fact_ingredients_recette f
          join dim_ingredient i using (ingredient_id)
         where f.recette_id = r.recette_id
           and i.nom_ingredient = any (r.morceaux)) <> cardinality(r.morceaux) then
      raise notice 'Inchangée (absente ou déjà réparée) : %', r.recette_id;
      continue;
    end if;

    select ingredient_id into nouvel_id
      from dim_ingredient
     where nom_ingredient = r.ligne
     order by ingredient_id
     limit 1;
    if nouvel_id is null then
      -- dim_ingredient n'a pas de numérotation automatique.
      select coalesce(max(ingredient_id), 0) + 1 into nouvel_id from dim_ingredient;
      insert into dim_ingredient (ingredient_id, nom_ingredient)
      values (nouvel_id, r.ligne);
    end if;

    delete from fact_ingredients_recette f
     using dim_ingredient i
     where f.ingredient_id = i.ingredient_id
       and f.recette_id = r.recette_id
       and i.nom_ingredient = any (r.morceaux);

    insert into fact_ingredients_recette (recette_id, ingredient_id)
    values (r.recette_id, nouvel_id)
    on conflict do nothing;
  end loop;

  delete from dim_ingredient i
   where i.nom_ingredient in ('"1 poulet fermier denviron 1', '"1 poulet à rôtir denviron 1', '(désossé', '1 chevreuil de 2', '1 courge butternut de 1', '1 langue de 1', '1 rôti de porc de 1', '1 rôti de veau de 1', '1 rôti de veau de 1 à 1', '1 échine de porc fermier de 1', '2 kg', '2 kg environ', '2 kg"', '5 kg', '5 kg bardé', '8 kg', '8 kg"', 'c’est mieux)')
     and not exists (select 1 from fact_ingredients_recette f
                      where f.ingredient_id = i.ingredient_id);
end $$;
