-- Nettoyage du catalogue importé (recettes récupérées sur Internet).
--
-- Équipements : le site d'origine glissait des publicités et des liens
-- d'affiliation dans la liste du matériel (« 1 top 5 des meilleures
-- passoires », « 1 set 3 poêles », marques). On les ramène au matériel
-- qu'ils désignent, on fusionne les doublons (« 1 pôele » et « 1 poêle ») et
-- on retire ce qui n'est pas du matériel (« 1 amazon echo »).
--
-- Ingrédients : « moutarde deau » dans les Spaetzle est un demi-verre d'eau ;
-- compté comme de la moutarde, il faussait les scores de la recette.
--
-- La migration s'appuie sur les noms, pas sur les identifiants : elle peut
-- être rejouée sans effet, et appliquée telle quelle à une autre base qui a
-- le même catalogue.

do $$
declare
  paire text[];
  ancien_id integer;
  nouveau_id integer;
begin
  -- [ancien nom, nouveau nom] : si le nouveau nom existe déjà, les recettes
  -- de l'ancien lui sont rattachées puis l'ancien est supprimé ; sinon,
  -- l'ancien est simplement renommé.
  foreach paire slice 1 in array array[
    ['1 pôele', '1 poêle'],
    ['1 set 3 poêles', '1 poêle'],
    ['1 top 5 des meilleures passoires', '1 passoire'],
    ['1 top des meilleures plaques à four', '1 plaque à four'],
    ['1 top des meilleures plaques a four', '1 plaque à four'],
    ['1 top des meilleurs papiers sulfurisés', '1 papier sulfurisé'],
    ['1 table induction saphirmatt electrolux', '1 plaque de cuisson'],
    ['1 cookeo infinity de moulinex', '1 multicuiseur'],
    ['1 cookeo infinity', '1 multicuiseur'],
    ['1 marmite marmiton', '1 marmite'],
    ['1 marmiton', '1 marmite'],
    ['1 appareils à fondue', '1 appareil à fondue'],
    ['1 frigo', '1 réfrigérateur'],
    ['1 grands récipient', '1 grand récipient']
  ] loop
    select equipement_id into ancien_id
      from dim_equipement where nom_equipement = paire[1];
    continue when ancien_id is null;

    select equipement_id into nouveau_id
      from dim_equipement where nom_equipement = paire[2];

    if nouveau_id is null then
      update dim_equipement set nom_equipement = paire[2]
        where equipement_id = ancien_id;
    else
      insert into fact_recette_equipement (recette_id, equipement_id)
        select recette_id, nouveau_id
          from fact_recette_equipement
          where equipement_id = ancien_id
        on conflict do nothing;
      -- Les liens vers l'ancien équipement partent avec lui (ON DELETE
      -- CASCADE) : ils viennent d'être recopiés vers le nouveau.
      delete from dim_equipement where equipement_id = ancien_id;
    end if;
  end loop;
end $$;

-- Publicités sans rapport avec le matériel de la recette.
delete from dim_equipement
  where nom_equipement in (
    '1 amazon echo',
    '1 pour vous guider en cuisine au quotidien'
  );

update dim_ingredient
  set nom_ingredient = '0.5 verre d''eau (ou de bière)'
  where nom_ingredient = '"0.5 verre de moutarde deau (ou de la biere)"';
