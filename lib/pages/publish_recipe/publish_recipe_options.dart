// Choix proposés par le formulaire : identifiant dans la base et libellé.
//
// Identifiants des tables dim_* (identiques dans tous les projets : le
// catalogue est importé avec ses identifiants). publier_recette les vérifie.
const dishTypeChoices = [
  (5, 'Plat principal'),
  (3, 'Entrée'),
  (2, 'Dessert'),
  (1, 'Apéritif'),
  (4, 'Petit-déjeuner'),
  (6, 'Snack'),
];
const dietChoices = [
  (1, 'Avec viande'),
  (2, 'Avec poisson, sans viande'),
  (4, 'Végétarien'),
  (3, 'Végan'),
];
const allergenChoices = [
  (5, 'Gluten'),
  (6, 'Lactose'),
  (9, 'Œuf'),
  (1, 'Arachide'),
  (4, 'Fruits à coque'),
  (3, 'Crustacés'),
  (7, 'Mollusques'),
  (10, 'Poisson'),
  (12, 'Soja'),
  (11, 'Sésame'),
  (2, 'Céleri'),
  (8, 'Moutarde'),
  (13, 'Sulfites'),
];
const occasionChoices = [
  (8, 'Quotidien'),
  (9, 'Rapide'),
  (3, 'Familial'),
  (4, 'Festif'),
  (1, 'Barbecue'),
  (2, 'Été'),
  (5, 'Hiver'),
  (6, 'Noël'),
  (7, 'Pâques'),
];
