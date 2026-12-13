"""Petit échantillon d'ingrédients et résultats attendus, versionné.

L'app reclasse elle-même les ingrédients en Dart, avec les mêmes règles que les scripts
Python. La comparaison sur toute la base demande BDD/, non versionné. Cet échantillon la
rend possible partout : test/rules/ingredient_rules_parity_test.dart compare l'app à
test/data/ingredients_attendus.json, écrit par ce script.

Les résultats viennent des fonctions de texte_ingredient.py, saison_mapping.py et
carbone_mapping.py, jamais de l'app. nutrition_mapping.py ne classe aucune ligne : le
score santé part du produit et de la masse trouvés par le score carbone.

Les lignes sont inventées, sur le modèle du catalogue : au moins une par règle de saison,
par règle de carbone et par unité (sauf « petite boîte », jamais atteinte : l'adjectif est
retiré avant), puis les pièges de lecture. Ajouter une ligne ici avec toute nouvelle règle.

À relancer après toute modification de ces scripts, dans cet ordre :
  python3 scripts/saison_mapping.py && python3 scripts/carbone_mapping.py
  python3 scripts/echantillon_ingredients.py
Puis relire la différence avec « git diff » : chaque résultat changé doit être voulu.
"""

import json
from pathlib import Path

from carbone_mapping import analyser
from saison_mapping import produits
from texte_ingredient import norm, principal

ROOT = Path(__file__).resolve().parent.parent
SORTIE = ROOT / 'test' / 'data' / 'ingredients_attendus.json'

VIANDES = """
1.5 kg de boeuf macreuse
800 g de paleron
1 rosbif
1 langue de boeuf
4 steaks hachés
1 kg de blanquette de veau
2 escalopes de veau
1 filet mignon de porc
1 gigot d agneau
1 épaule d agneau
6 côtelettes d agneau
4 côtelettes de porc
1 poulet fermier
8 pilons de poulet
3 blancs de poulet
4 cuisses de poulet
2 escalopes de dinde
1 magret de canard
1 canard
2 cuisses de canard confites
1 lapin
200 g de lardons fumés
100 g de lard
4 tranches de bacon
6 tranches de jambon cru
2 jambon
1 chorizo
8 merguez
4 saucisses de Strasbourg
4 saucisses
300 g de chair à saucisse
2 boudins noirs
1 boudin noir
1 saucisson
200 g de foie gras
4 paupiettes
4 cailles
1 pintade
150 g de pancetta
2 andouillettes
1 kg de viande à pot-au-feu
1 kg de chevreuil
200 g de gésiers
"""

POISSONS = """
2 pavés de saumon
4 tranches de saumon fumé
1 steak de thon
1 thon en boîte
4 dos de cabillaud
2 filets de lieu
1 poisson entier
12 noix de Saint-Jacques
20 crevettes
300 g de fruits de mer
1 kg de moules
2 calamars
8 anchois
10 bâtonnets de surimi
1 homard
2 truites
400 g de morue
1 rouget
2 rougets
12 huîtres
"""

LAITAGES = """
3 oeufs
100 g de beurre
1 noix de beurre
50 g de matière grasse
crème fraîche
20 cl de crème liquide
1/2 litre de lait
100 g de gruyère râpé
80 g d emmental
50 g de parmesan
150 g de comté
2 mozzarella
4 tranches de cheddar
2 gouda
1 crottin de chèvre
1 feta
1 camembert
1 reblochon
8 raclette
200 g de tomme de Savoie
250 g de ricotta
2 yaourts nature
fromage
4 toastinettes
1 mont d or
100 g de roquefort
"""

FECULENTS = """
6 pommes de terre
1 patate douce
500 g de spaghetti
250 g de riz
100 g de semoule
1 verre de quinoa
200 g de boulgour
500 g de gnocchis
200 g de farine
2 cuillères à soupe de maïzena
1 baguette
chapelure
8 pain de mie
4 pains à burger
1 pâte brisée
1 pâte feuilletée
2 bouchées feuilletées
1 pâte à pizza
6 tortillas
200 g de lentilles
200 g de pois chiches
1 pois chiches en boîte
250 g de haricots blancs
1 boîte de haricots rouges
4 crêpes
200 g de ravioles
1 sachet de chips nachos
"""

LEGUMES = """
2 oignons
3 échalotes
1 tête d ail
4 gousses d ail
2 carottes
4 poireaux
3 navets
2 courgettes
1 aubergine
2 poivrons rouges
4 tomates
10 tomates cerises
1 boîte de concentré de tomates
20 cl de coulis de tomate
400 g de tomates pelées
250 g de champignons de Paris
20 g de morilles
500 g d épinards
1 chou-fleur
1 chou fleur
2 choux fleurs
1 brocoli
500 g de choux de Bruxelles
1 chou chinois
1 chou rouge
1 chou frisé
1 chou
300 g de haricots verts
200 g de petits pois
1 céleri-rave
2 branches de céleri
1 concombre
2 avocats
1 laitue
1 salade verte
1 salade de fruits
1 poignée de mâche
4 endives
1 bulbe de fenouil
1 botte de radis
1 butternut
1 potimarron
1 piment oiseau
20 olives noires
5 cornichons
1 kg de choucroute
30 g de gingembre
1 cuillère à café de gingembre en poudre
4 artichauts
200 g de fèves
12 asperges vertes
1 épi de maïs
200 g de maïs
1 betterave
1 botte de cresson
3 panais
500 g de salsifis
1 kg de topinambours
1 botte de blettes
200 g de germes de soja
500 g de légumes
12 châtaignes
4 nems
100 g de guacamole
"""

FRUITS = """
1 citron
3 cuillères à soupe de jus de citron
1 citron vert
1 lime
3 pommes
2 poires
2 bananes
1 mangue
1 ananas
2 oranges
3 kiwis
10 pruneaux
50 g de raisins secs
1 grappe de raisin
1 huile de pépins de raisin
1 noix de coco
50 g de noix de coco râpée
12 noix
30 noisettes
100 g d amandes
2 cuillères à soupe de pignons
50 g de cacahuètes
1 pot de beurre de cacahuète
100 g de noix de cajou
4 clémentines
4 mandarines
1 carambole
10 dattes
300 g de cerises
2 fruits de la passion
1 grenade
2 kakis
1 pamplemousse
500 g de rhubarbe
250 g de fraises
100 g de cassis
100 g de groseilles
1 melon
4 pêches
6 abricots
125 g de framboises
1/4 de pastèque
6 figues
125 g de myrtilles
8 prunes
3 nectarines
500 g de reines-claudes
2 coings
"""

HERBES_ET_EPICES = """
1 bouquet de persil
2 branches de thym
10 feuilles de basilic
1 botte de coriandre
1 botte de ciboulette
2 feuilles de laurier
menthe
aneth
1 brin d estragon
1 brin de romarin
1 cuillère à soupe d herbes de Provence
poivre
1 pincée de noix de muscade
1 cuillère à café de paprika
2 cuillères à café de curry
cumin
1 bâton de cannelle
1 cuillère à café de curcuma
2 clous de girofle
1 gousse de vanille
1 pincée de safran
sauge
2 cuillères à soupe de sésame
"""

EPICERIE = """
3 cuillères à soupe d huile d olive
1 cuillère à soupe d huile d arachide
1 cuillère à soupe d huile de colza
1 cuillère à soupe d huile de noix
2 cuillères à soupe d huile de maïs
100 g de sucre roux
2 morceaux de sucre
4 carrés de chocolat
1 cuillère à soupe de miel
1 sachet de levure
3 feuilles de gélatine
2 gélatine
1 cuillère à soupe de moutarde
ketchup
1 pot de mayonnaise
3 cuillères à soupe de sauce soja
1 cuillère à soupe de nuoc-mâm
1 cuillère à café d harissa
1 filet de vinaigre
20 cl de vin blanc
1 bouteille de vin rouge
1 canette de bière
50 cl de cidre
20 cl de béchamel
1 pot de sauce bolognaise
2 cuillères à soupe de sauce barbecue
1 cuillère à soupe de sauce worcestershire
1 cuillère à soupe de saindoux
50 g de margarine
5 cl de cognac
3 cl de rhum
"""

# Ni masse ni carbone, sauf si un vrai produit est écrit avant.
NEGLIGEABLES = """
50 cl d eau
1 pincée de sel
1 cube de bouillon de volaille
1 bouillon de poule
1 l de court-bouillon
6 glaçons
1 bouquet garni
0.25 orange séchée
1 cuillère à café de bicarbonate
1 poulet et son bouillon
2 carottes et 1 pincée de sel
"""

UNITES = """
2 kilos de tomates
500 gr de carottes
500 mg de safran
2 dl de jus de citron
250 ml de lait
2 cas d huile
1 cac de moutarde
2 tasses de riz
3 cubes de fromage
1 brique de crème liquide
1 barquette de fraises
1 barquette de tomates cerises
1 paquet de pâtes
1 tablette de chocolat
2 morceaux de poulet
2 dés de gingembre
1 zeste de citron
1 trait de citron
2 doigts de rhum
1 noisette de beurre
1 petite boîte de maïs
1 filet de citron
1 filet de poulet
"""

# Écritures qui trompent : quantités, accents, apostrophes perdues, alternatives.
PIEGES = """
un oignon
une grosse carotte
demi concombre
une demi courgette
une demie courgette
2 demi poivrons
1,5 kg de poireaux
1 / 2 chou
3/4 l de lait
0 tomate
2 belles tomates
1 petit poireau
Quelques tomates
2 GROS OIGNONS
7 Poireaux bien frais du marché
500 g d'Épinards frais
3 cuillères à soupe d’huile d’olive
3 jaunes d'œufs
3 jaunes doeuf
2 cuillères lhuile dolive
1 gousse dail
coeur dartichaut
"1 mont dor"
1 `oignon` émincé
2 tomates (ou 1 boîte)
2 tomates fraîches ou pelées
4 tomates (en conserve hors saison)
1 boîte de tomates ou 4 tomates fraîches
(facultatif) 2 carottes
(1 oignon)
1 courgette ou 1 aubergine
200 g de beurre ou de margarine
1 boîte de petits pois
200 g de petits pois surgelés
200 g de tomates séchées
1 cuillère à soupe d ail en poudre
1 cuillère à soupe de confiture de fraise
1 verre de jus d orange
20 cl de lait de coco
3 boîtes de concentré de tomates
1 carotte, 1 navet et 1 poireau
noix de beurre ou huile
100 g de noisettes de beurre
1 salade mais pas trop grosse
mais
mélange de graines
un ingrédient mystère
1 sachet de mloukhia
"""

# Espaces en trop et espace insécable, écrits ainsi pour qu'un éditeur ne les retire pas.
ESPACES = '  2   tomates   mûres  \n2\u00a0tomates'

GROUPES = [VIANDES, POISSONS, LAITAGES, FECULENTS, LEGUMES, FRUITS, HERBES_ET_EPICES,
           EPICERIE, NEGLIGEABLES, UNITES, PIEGES, ESPACES]


def attendu(ligne: str) -> dict:
    impact = analyser(ligne)
    return {
        'normalise': norm(ligne),
        'principal': principal(norm(ligne)),
        'saison': produits(ligne),
        # Même forme que BDD/attendu_carbone.json : null = inconnu, 0 = négligeable.
        'carbone': [round(impact[1], 3), impact[0]] if impact else impact,
    }


def main() -> None:
    lignes = [ligne for groupe in GROUPES for ligne in groupe.split('\n') if ligne]
    assert len(lignes) == len(set(lignes)), 'ligne en double'
    # Une ligne de fichier par ingrédient, pour des différences faciles à relire.
    corps = ',\n'.join(
        f'{json.dumps(ligne, ensure_ascii=False)}: {json.dumps(attendu(ligne), ensure_ascii=False)}'
        for ligne in lignes)
    SORTIE.parent.mkdir(exist_ok=True)
    SORTIE.write_text('{\n' + corps + '\n}\n', encoding='utf-8')
    print(f'{SORTIE.relative_to(ROOT)} : {len(lignes)} ingrédients')


if __name__ == '__main__':
    main()
