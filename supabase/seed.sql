-- Données de démonstration, pour une base locale uniquement (supabase start / supabase db reset).
-- Jamais appliquées sur les projets hébergés : ceux-ci reçoivent l'export réel de BigQuery.
-- Repris de database/supabase_schema.sql.

insert into dim_allergene (allergene_id, libelle) values
  (1, 'arachide'), (2, 'celeri'), (3, 'crustaces'), (4, 'fruits_a_coque'),
  (5, 'gluten'), (6, 'lactose'), (7, 'mollusques'), (8, 'moutarde'),
  (9, 'oeuf'), (10, 'poisson'), (11, 'sesame'), (12, 'soja'), (13, 'sulfites');

insert into dim_regime (regime_id, libelle) values
  (1, 'carnivore'), (2, 'pescetarian'), (3, 'vegan'), (4, 'vegetarian');

insert into dim_occasion (occasion_id, libelle) values
  (1, 'barbecue'), (2, 'ete'), (3, 'familial'), (4, 'festif'),
  (5, 'hiver'), (6, 'noel'), (7, 'paques'), (8, 'quotidien'), (9, 'rapide');

insert into dim_type_plat (type_plat_id, libelle) values
  (1, 'aperitif'), (2, 'dessert'), (3, 'entree'), (4, 'petit_dejeuner'),
  (5, 'plat_principal'), (6, 'snack');

insert into dim_temps_bin (temps_bin_id, libelle, min_minutes, max_minutes) values
  (1, '<30min', 0, 29), (2, '30-60min', 30, 60), (3, '60-90min', 61, 90),
  (4, '90-120min', 91, 120), (5, '120-150min', 121, 150), (6, '150-180min', 151, 180),
  (7, '180-210min', 181, 210), (8, '210-240min', 211, 240), (9, '240-270min', 241, 270),
  (10, '270-300min', 271, 300), (11, '300-330min', 301, 330), (12, '330-360min', 331, 360),
  (13, '>360min', 361, 99999);

insert into dim_equipement (equipement_id, nom_equipement) values
  (1, 'Four'), (2, 'Poele'), (3, 'Mixeur'), (4, 'Casserole'), (5, 'Saladier');

insert into dim_ingredient (ingredient_id, nom_ingredient) values
  (1, 'Quinoa'), (2, 'Pois chiches'), (3, 'Tomate'), (4, 'Concombre'),
  (5, 'Saumon'), (6, 'Riz complet'), (7, 'Courgette'), (8, 'Pomme'),
  (9, 'Flocons d avoine'), (10, 'Lait vegetal'), (11, 'Carotte'), (12, 'Lentilles');

insert into fact_recette_base (recette_id, titre, photo, duree_minute, temps_bin_id) values
  ('demo-quinoa-bowl', 'Bowl quinoa et pois chiches', '', 25, 1),
  ('demo-saumon-riz', 'Saumon et riz complet', '', 35, 2),
  ('demo-soupe-lentilles', 'Soupe de lentilles et carottes', '', 45, 2),
  ('demo-porridge-pomme', 'Porridge pomme avoine', '', 15, 1);

insert into fact_ingredients_recette (recette_id, ingredient_id) values
  ('demo-quinoa-bowl', 1), ('demo-quinoa-bowl', 2), ('demo-quinoa-bowl', 3), ('demo-quinoa-bowl', 4),
  ('demo-saumon-riz', 5), ('demo-saumon-riz', 6), ('demo-saumon-riz', 7),
  ('demo-soupe-lentilles', 11), ('demo-soupe-lentilles', 12),
  ('demo-porridge-pomme', 8), ('demo-porridge-pomme', 9), ('demo-porridge-pomme', 10);

insert into fact_recette_allergene (recette_id, allergene_id) values
  ('demo-saumon-riz', 10), ('demo-porridge-pomme', 5);

insert into fact_recette_equipement (recette_id, equipement_id) values
  ('demo-quinoa-bowl', 5), ('demo-saumon-riz', 2), ('demo-soupe-lentilles', 4), ('demo-porridge-pomme', 4);

insert into fact_recette_occasion (recette_id, occasion_id) values
  ('demo-quinoa-bowl', 9), ('demo-saumon-riz', 8), ('demo-soupe-lentilles', 5), ('demo-porridge-pomme', 8);

insert into fact_recette_regime (recette_id, regime_id) values
  ('demo-quinoa-bowl', 3), ('demo-saumon-riz', 2), ('demo-soupe-lentilles', 3), ('demo-porridge-pomme', 3);

insert into fact_recette_type_plat (recette_id, type_plat_id) values
  ('demo-quinoa-bowl', 5), ('demo-saumon-riz', 5), ('demo-soupe-lentilles', 5), ('demo-porridge-pomme', 4);

insert into quiz (quiz_id, title, description, difficulty) overriding system value values
  (1, 'Bases de nutrition', 'Quelques questions pour tester les bases.', 1);

insert into quiz_question (question_id, quiz_id, question_text, explanation, order_index) overriding system value values
  (1, 1, 'Quel macronutriment fournit le plus d energie par gramme ?', 'Les lipides apportent environ 9 kcal par gramme.', 1),
  (2, 1, 'Quel plat est generalement le plus riche en fibres ?', 'Les legumes secs comme les lentilles sont riches en fibres.', 2),
  (3, 1, 'Pourquoi varier les sources de proteines ?', 'Cela aide a diversifier les apports en acides amines et micronutriments.', 3);

insert into quiz_option (question_id, option_text, is_correct, order_index) values
  (1, 'Glucides', false, 1), (1, 'Proteines', false, 2), (1, 'Lipides', true, 3), (1, 'Eau', false, 4),
  (2, 'Soda', false, 1), (2, 'Lentilles', true, 2), (2, 'Beurre', false, 3), (2, 'Sucre blanc', false, 4),
  (3, 'Pour eviter la monotonie nutritionnelle', true, 1), (3, 'Pour supprimer tous les glucides', false, 2),
  (3, 'Pour manger moins de legumes', false, 3), (3, 'Pour remplacer l eau', false, 4);

-- Les quiz ci-dessus imposent leurs identifiants : on recale les compteurs pour que
-- les prochains quiz créés ne réutilisent pas les mêmes numéros.
select setval(pg_get_serial_sequence('public.quiz', 'quiz_id'), (select max(quiz_id) from public.quiz));
select setval(pg_get_serial_sequence('public.quiz_question', 'question_id'), (select max(question_id) from public.quiz_question));
