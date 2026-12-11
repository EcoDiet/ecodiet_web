# Table de poids des ingrédients : conception

Date : 11 décembre 2026. Branche : `dev-esteban`, créée depuis `main`.
État : validée par Estéban le 11 décembre 2026, avec ses corrections (CO2 sur le poids
avec os, ajout du CO2 par portion). Rien n'est codé.

## Pourquoi

L'app estime déjà les calories, les macronutriments (Ciqual 2025) et le CO2
(Agribalyse 4) de chaque recette. Quand un ingrédient n'est pas en grammes, elle
utilise un poids par pièce, parfois très faux : « 4 cuisses de lapin » compte pour
4 lapins entiers (4,8 kg), « 1 cuisse de dinde » pour 150 g.

La cause : un seul poids par mot-clé dans `scripts/carbone_mapping.py`. Sans règle
pour le morceau, l'app prend celle de l'animal.

## Objectifs

1. Une table de correspondances lisible et modifiable dans un tableur :
   « 1 cuisse de lapin = 225 g brut, 195 g sans os ».
2. La compléter pour les morceaux et pièces présents dans les recettes.
3. Le poids avec os pour le CO2, le poids sans os pour les macros.
4. Ne plus jamais prendre le poids de l'animal entier pour un morceau.
5. Afficher aussi le CO2 par portion.

## Hors périmètre

- Ajouter un nombre de portions aux 300 recettes du catalogue, qui n'en ont pas.
- Changer les valeurs Agribalyse ou Ciqual, ou le produit associé à un ingrédient.
- Importer les 1 016 recettes Marmiton dans l'app.
- Fusionner la branche `kcal-pipeline-handoff` : on reprend ses poids utiles, en
  citant la source, sans ses fichiers de données (environ 10 Mo).

## Approches étudiées

| Approche | Avantages | Inconvénients |
|---|---|---|
| **CSV dans le projet (choisie)** | S'ouvre dans Excel, changements relus dans git, réutilise les scripts actuels | Redéployer pour corriger un poids |
| Table Supabase | Correction sans redéployer | Migration et chargement en plus, pour des poids qui changent rarement |

## La table : `data/poids_ingredients.csv`

Une ligne par couple ingrédient + pièce :

| Colonne | Sens | Exemple |
|---|---|---|
| `ingredient` | nom simple, au singulier | `lapin` |
| `piece` | morceau, unité ou `entier` | `cuisse` |
| `expressions` | textes reconnus, séparés par une barre verticale | `cuisse de lapin` |
| `poids_brut_g` | poids acheté, avec os | `225` |
| `poids_net_g` | poids mangeable, sans os | `195` |
| `source` | lien ou origine du poids | fiche Pomona |
| `statut` | `source`, `estime` ou `a_verifier` | `source` |

- Les expressions s'écrivent en français normal. Le script gère accents, majuscules et
  pluriels.
- Les mesures de cuisine y vont aussi : `huile d'olive` + `cuillère à café` = 5 g.
  L'ingrédient `*` donne la valeur générale d'une mesure (`*` + `pincée` = 1 g).
- `statut` porte sur le poids brut. Les poids sans os sont calculés : 30 % d'os pour la
  volaille et l'agneau (hypothèse), 13 % pour le lapin (déduit d'un rapport muscle/os
  d'environ 6,5, https://orgprints.org/id/file/53243).

## Choix du poids, dans l'ordre

1. **Quantité en tête de ligne** (« 700 g de lapin ») : telle quelle.
2. **Poids écrit plus loin** (« 1 poulet de 2 kg ») : il passe avant la table.
   - « de 500 g », « 500 g chacun » ou « 500 g pièce » : multiplié par le nombre.
   - Entre parenthèses, sans « chacun » ni « pièce » (« 6 cuisses (environ 1 kg) ») :
     poids total.
   - « 1,8 à 2 kg » : la moyenne.
3. **Table**, ingrédient + pièce : l'expression la plus longue l'emporte.
4. **Table**, mesure générale (`*`).
5. **Morceau de viande reconnu mais absent de la table** : poids inconnu.
6. **Autres cas** : les valeurs par défaut actuelles.

Un nombre d'au moins 100 sans unité (« 400 poitrine de porc ») est lu en grammes : le
« g » a été oublié dans la recette.

**Os.** Décision d'Estéban : le CO2 utilise le poids brut (avec os), les macros le poids
net (sans os). Un poids écrit pour un morceau avec os est un poids brut ; le net s'en
déduit avec le rapport net/brut de la table, sauf si la ligne dit « désossé » ou « sans
os ». Cela vaut aussi pour « 450 g de cuisses de poulet » (cas 1), mais pas pour « 1 kg de
poulet », où rien ne dit qu'il y a des os.

Limite connue : les produits Agribalyse utilisés décrivent la viande seule (« Poulet, haut
de cuisse, viande, cru »). Si leurs valeurs tiennent déjà compte des os, le CO2 d'un morceau
avec os est surestimé, d'environ 40 % quand les os font 30 % du poids. La documentation
consultée ne tranche pas.

**Poids inconnu.** La ligne compte comme non reconnue. Si c'est une viande, l'app affiche
« Estimation indisponible » au lieu d'un total trompeur.

## Ce qui change dans le code

- `data/poids_ingredients.csv` : nouveau.
- `scripts/carbone_mapping.py` : lit et vérifie la table, applique l'ordre ci-dessus,
  exporte les poids dans `assets/data/carbone.json`.
- `lib/services/carbon_calculator.dart` : même logique que le script.
- `lib/services/nutrition_calculator.dart` : reprend ce poids ; sa propre lecture des
  poids écrits disparaît. Le sel et les bouillons gardent leurs règles.
- Carte « Impact carbone » de la fiche recette : une ligne en plus, « Par portion :
  850 g CO2e ». Sans nombre de portions (catalogue) : « Recette entière : 3,4 kg CO2e ».
  La valeur par kg de plat et la note A à E restent.
- Aucun changement de base de données.

Le script refuse une table invalide : poids manquant ou négatif, net supérieur au brut,
source vide, statut inconnu ou expression en double.

## Contenu de la première version

Déjà trouvés (brut / net) : lapin cuisse 225/195, râble 350/300, entier 1450/1250 ;
dinde cuisse 1000/700 ; poulet cuisse 220/155, pilon 100/70 ; souris d'agneau 450/315 ;
joue de porc 50/50. Source : fiches Pomona, à citer ligne par ligne.

À vérifier, repris de la branche kcal : aile de poulet 105/75, cœur de canard 25/25,
oignon grelot 15/15, jaune d'œuf 17/17.

À compléter : jarret, pied, rôti et filet mignon de porc ; rôti, pied et langue de veau ;
gigot, épaule et côtelette d'agneau ; cuisse de canard ; queue et joue de bœuf ; poulet, dinde, canard, canette, pintade,
caille, coquelet, pigeon, oie et chapon entiers. Une valeur sans source trouvée est
marquée `a_verifier`.

Les mesures de cuisine et les fruits et légumes courants sont repris dans la table avec la
source « valeur actuelle de l'app » et le statut `estime`. Les autres poids par pièce restent
dans le script, comme solution de repli quand la table n'a rien.

## Vérification

Tests en Dart, et les mêmes cas côté script :

| Ligne | Brut (CO2) | Net (macros) |
|---|---|---|
| 4 cuisses de lapin | 900 g | 780 g |
| 1 cuisse de dinde | 1 000 g | 700 g |
| 1 cuisse de dinde d'environ 700 g | 700 g | 490 g |
| 2 cuillères à café d'huile d'olive | 10 g | 10 g |
| 12 ailes de poulet | 1 260 g | 900 g |
| 450 g de cuisses de poulet | 450 g | 317 g |
| 450 g de cuisses de poulet désossées | 450 g | 450 g |
| 400 poitrine de porc | 400 g | 400 g |
| 1 queue de porc (absente de la table) | inconnu | inconnu |

- Un fichier de cas commun est lu par les tests du script et de l'app : ils doivent
  donner le même résultat. Le test du script se lance à la main.
- Comparaison avant/après sur les 1 016 recettes Marmiton : liste des plus gros écarts,
  et nombre de recettes devenues « indisponibles ».
- `flutter analyze` sans message et tous les tests au vert. Le test actuel qui attend
  700 g pour « 1 cuisse de dinde d'environ 700g » passe à 490 g, car l'os est retiré.

## Décisions

D'Estéban : CSV ; poids avec os pour le CO2 ; estimation masquée quand le poids d'une viande
est inconnu ; départ de `main` ; CO2 par portion.

De Claude : recette entière affichée quand le nombre de portions manque ; « kg CO2e par kg de
plat » calculé sur les poids bruts, au numérateur comme au dénominateur.
