"""Impact carbone des ingrédients, d'après Agribalyse 4 (ADEME).

Source : ADEME, AGRIBALYSE 4 - Synthèse (licence ouverte), portail data.ademe.fr,
indicateur « Changement climatique » en kg CO2e par kg de produit, et AGRIBALYSE 4 -
Détail par étape pour sa répartition (agriculture, transformation, emballage, transport,
supermarché et distribution, consommation). L'extrait utilisé est figé dans
scripts/agribalyse4_climat.json (« co2 » : total, « etapes » : les six étapes).

Chaque ligne d'ingrédient (texte libre : « 1.5 kg de boeuf macreuse », « 2 oignons »)
reçoit :
  - un produit Agribalyse, par mots-clés (la règle qui apparaît le plus tôt dans la
    ligne l'emporte, puis la plus longue) ;
  - une masse estimée en grammes : quantité et unité, poids écrit dans la ligne, table
    data/ingredients.csv ou data/poids_ingredients.csv, ou à défaut poids par pièce de la règle. Le carbone
    compte le poids brut (avec os), le score santé le poids net (sans os).
L'eau, le sel, le bouillon et les glaçons sont ignorés : ils ne pèsent presque rien
en carbone et leur masse diluerait l'intensité du plat.

Sortie : assets/data/carbone.json. Il contient les règles, les unités et les valeurs
Agribalyse (pas une liste de lignes déjà classées) : l'app classe elle-même chaque ligne
au chargement (lib/services/carbon_calculator.dart), y compris celles des recettes
ajoutées après coup.

Si BDD/DIM/DIM_INGREDIENTS.csv (non versionné) est présent, le script classe aussi la
base actuelle, écrit BDD/attendu_carbone.json (comparé à l'app par
test/ingredient_rules_parity_test.dart) et, avec --rapport, liste les lignes inconnues.

Les ingrédients de data/ingredients.csv ont leurs propres règles, en plus de REGLES. Après
avoir modifié ce fichier, lancer plutôt scripts/generer_ingredients.py, qui fait tout.

Usage : python3 scripts/carbone_mapping.py [--rapport]
"""

import csv
import json
import re
import sys
from collections import Counter
from pathlib import Path

from ingredients import lire_ingredients, motif
from nutrition_mapping import SUBSTITUTS
from poids_ingredients import (ANIMAUX, FILET, MORCEAUX, NOMBRE_MAX, PHYSIQUES, SANS_OS, SANS_VIANDE, TABLE,
                               lire_table, peser, poids_des_ingredients, quantite_simple)
from texte_ingredient import norm, principal

SCRIPTS = Path(__file__).resolve().parent
ROOT = SCRIPTS.parent

# Ingrédients sans impact notable : ignorés (ni masse ni carbone).
NEGLIGEABLE = re.compile(
    r'\b(eau|sel|gros sel|fleur de sel|bouillons?|fond (de|blanc|brun)|fumet|glacons?|'
    r'court[- ]bouillon|kub|tabasco|wasabi|glutamate|bicarbonate|nori|the|'
    # Écorce d'orange séchée (daube), bouquet garni : parfument, ne se mangent pas.
    r'oranges?\b.*\bsech\w*|bouquets? garnis?)\b'
)

# (motif, code AGB, grammes par pièce). Le motif s'applique au texte normalisé.
REGLES = [
    # Viandes
    (r'\b(boeuf|bœuf|bourguignon|macreuse|gite|jarret de boeuf|joue de boeuf|bavette|'
     r'rumsteck|entrecote|faux[- ]filet|onglet|basse[- ]cote|aiguillette|plat de cote|hampe)\b', '6202', 200),
    (r'\bpaleron\b', '6270', 200),
    (r'\b(rosbif|rosbeef|roti de boeuf)\b', '6202', 1000),
    (r'\blangues?( de boeuf)?\b', '40202', 1200),
    (r'\b(viande hachee|boeuf hache|steak hache|steaks haches|hache de boeuf)\b', '6252', 125),
    (r'\b(veau|blanquette|tendron|osso[- ]?buco)\b', '6560', 200),
    (r'\bescalopes? de veau\b', '6521', 150),
    (r'\bfraises? de veau\b', '6560', 200),  # un abat, pas le fruit
    (r'\b(porc|cochon|jambonneau|echine|filet mignon|mignons? de porc|travers|joue de porc|roti de porc|'
     r'cotes? de porc|poitrine de porc|palette)\b', '28003', 200),
    (r'\b(agneau|gigot|mouton|souris d agneau)\b', '21502', 200),
    (r'\bepaule d agneau\b', '21504', 1500),
    (r'\bcotelettes? (d agneau|de mouton)\b', '21500', 80),
    (r'\bcotelettes? de porc\b', '28100', 120),
    (r'\b(poulets?|volailles?|hauts? de cuisse)\b', '36016', 250),
    (r'\bpilons?\b', '36016', 120),
    (r'\b(blancs?|filets?|escalopes?|aiguillettes?) de (poulets?|volailles?)\b', '36017', 150),
    (r'\bcuisses? de poulets?\b', '36019', 250),
    (r'\bdindes?\b', '36304', 150),
    (r'\bmagrets?\b', '36206', 350),
    (r'\b(canards?|cuisses? de canards?)\b', '36203', 250),
    (r'\bconfit de canard|cuisses? de canard confites?\b', '8110', 250),
    (r'\blapins?\b', '34001', 1200),
    (r'\blardons?\b', '28720', 0),
    (r'\b(lard|poitrine fumee|poitrine salee)\b', '28720', 0),
    (r'\bbacon\b', '28727', 15),
    (r'\bjambon (cru|de bayonne|de parme|serrano|sec)\b', '28811', 20),
    (r'\bjambon\b', '28910', 45),
    (r'\bchorizo\b', '30315', 0),
    (r'\bmerguez\b', '30150', 60),
    (r'\b(knacks?|knackis?|saucisses? de (francfort|strasbourg)|hot[- ]dog)\b', '30134', 50),
    (r'\b(saucisses?|chipolatas?|diots?)\b', '30110', 100),
    (r'\bchair a saucisse\b', '30050', 0),
    (r'\bboudin\b', '8703', 120),
    (r'\bsaucisson\b', '30300', 0),
    (r'\bfoie gras\b', '8321', 0),
    (r'\bpaupiettes?\b', '6560', 150),
    # Poissons et fruits de mer
    (r'\bsaumon\b', '26036', 150),
    (r'\bsaumon fume\b', '26037', 30),
    (r'\bthon\b', '26076', 150),
    (r'\bthon (en boite|au naturel|a l huile)\b', '26039', 140),
    (r'\b(cabillaud|dos de cabillaud|merlu|colin|poisson blanc|lotte|dorade|bar|soles?|'
     r'saint[- ]pierre|eglefin|haddock)\b', '26043', 150),
    (r'\blieu\b', '26134', 150),
    (r'\b(poissons?|raies?|filets? de poisson)\b', '26043', 150),
    (r'\b(saint[- ]jacques|noix de saint[- ]jacques|petoncles?|noix de petoncle)\b', '10045', 25),
    (r'\b(crevettes?|gambas|langoustines?|scampis?)\b', '10021', 20),
    # Mélange surgelé (moules, calamars, crevettes…) : compté comme des moules.
    (r'\bfruits de mer\b', '10014', 0),
    (r'\bmoules?\b', '10014', 0),
    (r'\b(calamars?|encornets?|seiches?)\b', '10001', 100),
    (r'\banchois\b', '26187', 4),
    (r'\bsurimi\b', '26046', 15),
    # Produits laitiers et oeufs
    (r'\b(oeufs?|jaunes? d oeufs?|blancs? d oeufs?)\b', '22000', 55),
    (r'\bbeurre\b', '16400', 10),
    (r'\bnoix de beurre\b', '16400', 10),
    (r'\bmatiere grasse\b', '16400', 10),
    (r'\b(creme fraiche|creme epaisse|creme)\b', '19410', 0),
    (r'\b(creme liquide|creme fleurette|creme entiere liquide)\b', '19415', 0),
    (r'\blait\b', '19041', 0),
    (r'\b(gruyere|fromage rape|rape)\b', '12114', 0),
    (r'\bemmental\b', '12115', 0),
    (r'\bparmesan|parmigiano\b', '12120', 0),
    (r'\bcomte\b', '12110', 0),
    (r'\bmozzarella\b', '19590', 125),
    (r'\bcheddar\b', '12726', 20),
    (r'\bgouda\b', '12736', 30),
    (r'\b(chevre|buche de chevre|crottin)\b', '12812', 60),
    (r'\bfeta\b', '12061', 200),
    (r'\b(camembert|brie|coulommiers)\b', '12001', 250),
    (r'\b(reblochons?)\b', '12045', 450),
    (r'\braclette\b', '12749', 40),
    (r'\b(tomme|tome|beaufort|cantal|abondance)\b', '12758', 0),
    (r'\b(fromage blanc|faisselle|ricotta|mascarpone|boursin|fromage frais|'
     r'carre frais|kiri|vache qui rit)\b', '19646', 0),
    (r'\b(yaourt|yogourt|yaourts)\b', '19593', 125),
    (r'\bfromage\b', '12114', 0),
    # Féculents, pains, pâtes
    (r'\b(pommes? de terre|patates?)\b(?! douces?)', '4008', 150),
    (r'\bpatates? douces?\b', '4101', 300),
    (r'\b(pates|spaghettis?|tagliatelles?|penne|macaronis?|coquillettes?|fusilli|'
     r'lasagnes?|nouilles|vermicelles?|linguine)\b', '9810', 0),
    (r'\briz\b', '9100', 0),
    (r'\bsemoule\b', '9610', 0),
    (r'\bquinoa\b', '9340', 0),
    (r'\bboulgour\b', '9690', 0),
    (r'\bgnocchis?\b', '26264', 0),
    (r'\bfarine\b', '9435', 0),
    (r'\b(maizena|fecule|amidon)\b', '9510', 0),
    (r'\b(pains?|baguettes?)\b', '7001', 250),
    (r'\b(chapelure|croutons?|panure)\b', '7001', 0),
    (r'\bpain de mie\b', '7200', 25),
    # La cancoillotte, absente d'Agribalyse, est comptée comme un fromage fondu.
    (r'\b(toastinettes?|fromage fondu|tranchettes?|cancoillotte)\b', '12300', 20),
    (r'\b(pains? (pour|a) (hamburgers?|burgers?|hot ?dogs?)|pains? au lait|buns?)\b', '7259', 60),
    (r'\bpates? (brisee|sablee)s?\b', '23412', 230),
    (r'\bpates? feuilletees?\b', '23421', 230),
    (r'\b(bouchees? feuilletees?|vol[- ]au[- ]vent)\b', '23421', 25),
    (r'\bpate a pizza\b', '37001', 260),
    (r'\b(tortillas?|wraps?|galettes? de ble|fajitas?)\b', '7815_1', 40),
    (r'\b(lentilles?)\b', '20504', 0),
    (r'\bpois chiches?\b', '20516', 0),
    (r'\bpois chiches? (en boite|egouttes?|cuits?)\b', '20532', 0),
    (r'\bharicots? (blancs?|tarbais)|lingots|mojettes?|haricots? coco|soissons\b', '20501', 0),
    (r'\bharicots? rouges?\b', '20524', 0),
    # Légumes
    (r'\boignons?\b', '20034', 100),
    (r'\bechalotes?\b', '20097', 30),
    (r'\bail\b', '11000', 40),
    (r'\bgousses? d ail\b', '11000', 5),
    (r'\bcarottes?\b', '20009', 100),
    (r'\bpoireaux?\b', '20039', 150),
    (r'\bnavets?|rave\b', '20064', 100),
    (r'\bcourgettes?\b', '20020', 200),
    (r'\baubergines?\b', '20053', 250),
    (r'\bpoivrons?\b', '20041', 150),
    (r'\btomates?\b', '20047_1', 120),
    (r'\btomates? cerises?\b', '20172', 15),
    (r'\b(concentre de tomates?|double concentre)\b', '20268', 0),
    (r'\b(coulis|puree de tomates?|sauce tomate|passata|sauce salsa|salsa)\b', '20260', 0),
    (r'\b(tomates? pelees|tomates? concassees|pulpe de tomates?|tomates? en (boite|des|morceaux))\b', '20169', 0),
    (r'\bchampignons?|girolles?|cepes?|pleurotes?\b', '20079', 20),
    (r'\bmorilles?\b', '20105', 5),
    (r'\bepinards?\b', '20059', 0),
    (r'\bchou[- ]fleur\b', '20016', 800),
    (r'\bbrocolis?\b', '20057', 400),
    (r'\bchoux? de bruxelles\b', '20058', 15),
    (r'\bchou chinois|pak[- ]?choi\b', '20167', 500),
    (r'\bchou rouge\b', '20014', 1000),
    (r'\bchou frise\b', '20218', 1000),
    (r'\bchoux?\b', '20069', 1000),
    (r'\bharicots? verts?\b', '20061_1', 0),
    (r'\bpetits? pois\b', '20072', 0),
    (r'\bceleri[- ]rave\b', '20055', 600),
    (r'\bceleri\b', '20023', 40),
    (r'\bconcombres?\b', '20019', 300),
    (r'\bavocats?\b', '13004', 150),
    (r'\b(salade|laitue|mache|roquette|mesclun|scarole|frisee|batavia)\b', '25604', 10),
    (r'\bendives?\b', '20026', 100),
    (r'\bfenouils?\b', '20028', 250),
    (r'\bradis\b', '20045', 10),
    (r'\b(courge|butternut|potiron|potimarron|citrouille)\b', '20128', 1000),
    (r'\bpiments?( oiseau| frais| rouge| vert)?\b', '20151', 5),
    (r'\bolives?\b', '13147', 4),
    (r'\b(cornichons?|capres|relish)\b', '13147', 10),
    (r'\bchoucroute\b', '25220', 0),
    (r'\bgingembre\b', '11074', 0),
    (r'\bgingembre (en poudre|moulu)\b', '11006', 0),
    # Fruits
    (r'\bcitrons?( vert| jaune)?\b', '13009', 100),
    (r'\bjus de citrons?|jus d un citron|citron presse\b', '2028', 40),
    (r'\bcitron vert|limes?\b', '13067', 70),
    (r'\bpommes?\b(?! de terre)', '13039', 150),
    (r'\bpoires?\b', '13107', 150),
    (r'\bbananes?\b', '13005', 120),
    (r'\bmangues?\b', '13025_1', 300),
    (r'\bananas\b', '13002', 1000),
    (r'\boranges?\b', '13034', 200),
    (r'\bkiwis?\b', '13021', 80),
    (r'\bpruneaux?\b', '13042', 8),
    (r'\braisins? secs?\b', '13046', 0),
    (r'\braisins?\b', '13112', 0),
    (r'\b(noix de coco rapee|lait de coco|creme de coco)\b', '18041', 0),
    (r'\bnoix\b(?! de (muscade|saint|beurre|petoncle|coco|cajou))', '15005', 5),
    (r'\bnoisettes?\b(?! de beurre)', '15004', 1),
    (r'\b(amandes?|poudre d amande)\b', '15000', 1),
    (r'\bpignons?\b', '15025', 0),
    (r'\b(cacahuetes?|arachides?)\b', '15001', 1),
    (r'\b(beurre de cacahuetes?|pate d ?arachides?)\b', '15202', 0),
    # Herbes et épices
    (r'\bpersil(lade)?\b', '11014', 0),
    (r'\bthym\b', '11070', 0),
    (r'\bbasilic\b', '11033', 0),
    (r'\bcoriandre\b', '11094', 0),
    (r'\bciboulette|ciboule|oignons? (verts?|nouveaux?)\b', '11003', 0),
    (r'\blaurier\b', '11053', 0),
    (r'\b(menthe)\b', '11027', 0),
    (r'\baneth\b', '11093', 0),
    (r'\bestragon\b', '11092', 0),
    (r'\bromarin\b', '11068', 0),
    (r'\bherbes (de provence|aromatiques|fraiches|fines)|fines herbes\b', '11060', 0),
    (r'\bpoivre|baies roses\b', '11015', 0),
    (r'\b(muscade|noix de muscade)\b', '11048', 0),
    (r'\bpaprika|piment d espelette|piment de cayenne|chili\b', '11049', 0),
    (r'\b(curry|massala|garam|colombo|tandoori|ras el hanout|epices?)\b', '11005', 0),
    (r'\bcumin\b', '11042', 0),
    (r'\bcannelle\b', '11025', 0),
    (r'\bcurcuma\b', '11089', 0),
    (r'\bclous? de girofle|girofle|badiane|anis\b', '11015', 0),
    (r'\bvanille\b', '11065', 0),
    # Épicerie, sauces, boissons
    (r'\bhuile d olive|huile olive|huile dolive\b', '17270', 0),
    (r'\bhuile d arachide|huile darachide\b', '17040', 0),
    (r'\bhuile de colza\b', '17130', 0),
    (r'\bhuile\b', '17440', 0),
    (r'\bsucre roux|cassonade|vergeoise\b', '31017', 0),
    (r'\bsucre\b', '31016', 0),
    (r'\bmiel\b', '31008', 0),
    (r'\bchocolat\b', '31085', 0),
    (r'\blevure\b', '11046', 0),
    (r'\bgelatine\b', '11007', 2),
    (r'\bmoutarde\b', '11013', 0),
    (r'\bketchup\b', '11008', 0),
    (r'\bmayonnaise\b', '11054', 0),
    (r'\bsauce soja|soja sale|cuilleres?( a (soupe|cafe))? de soja\b', '11104', 0),
    (r'\bnuoc[- ]?mam|sauce (au |de )?poisson\b', '11194', 0),
    (r'\bharissa\b', '11112', 0),
    (r'\bvinaigre\b', '11018', 0),
    (r'\bvin blanc|vin jaune|muscadet|riesling\b', '5215', 0),
    (r'\bvin( rouge)?\b', '5214', 0),
    (r'\bbieres?\b', '5000', 0),
    (r'\bcidre\b', '5006', 0),
    # Compléments repérés dans le rapport des inconnus (approximations signalées).
    # « coeur dartichaut » : l'apostrophe a disparu dans une partie du catalogue.
    (r'\bd?artichauts?\b', '20052', 250),
    (r'\bfeves?\b', '20517', 0),
    (r'\bnems?\b', '25583', 50),
    (r'\b(chips (nachos|de mais|tortilla)|nachos|tortilla chips)\b', '38105', 0),
    (r'\basperges?\b', '20073', 25),
    (r'\b(mais)\b(?! (a|selon|pas|si|plus|bon|non))', '20066', 0),
    (r'\bgesiers?\b', '40700', 0),
    (r'\bsesame\b', '15010', 0),
    (r'\bsafran\b', '11039', 0),
    (r'\bbechamel\b', '11143', 0),
    (r'\b(chataignes?|marrons?)\b', '15024', 10),
    (r'\bnoix de cajou\b', '15019', 0),
    (r'\b(roquefort|bleu|fourme)\b', '12500', 0),
    (r'\bmont d ?or\b', '12001', 500),
    (r'\bsauce bolognaise|bolognaise\b', '11114', 0),
    (r'\bhomard\b', '10009', 0),
    (r'\btruites?\b', '27008', 150),
    (r'\bmorue\b', '26098', 0),
    (r'\b(galinette|grondin|rascasse|vive|congre|rouget|merlan)\b', '26043', 150),
    (r'\b(coques|palourdes?|tellines?|bulots?|huitres?)\b', '10014', 0),
    (r'\bsaindoux\b', '16520', 0),
    (r'\bgraisses? (de |d )canards?\b', '16550', 0),
    (r'\bgraisses? (de |d )?oies?\b', '16560', 0),
    (r'\bmargarine\b', '16615', 0),
    (r'\bcrepes?\b', '23799', 60),
    (r'\b(poules?|coqs?|chapons?|pintades?)\b', '36016', 1500),
    (r'\bcailles?\b', '36102', 200),
    (r'\b(pancetta|ventreche|petit sale)\b', '28720', 0),
    (r'\bandouillettes?|crepinettes?\b', '30110', 150),
    (r'\bviande a pot[- ]au[- ]feu|pot[- ]au[- ]feu\b', '6202', 0),
    (r'\b(sanglier|chevreuil|biche)\b', '6202', 0),
    (r'\bguacamole\b', '25620', 0),
    (r'\bsauce barbecue\b', '11100', 0),
    (r'\bsauce (d )?huitres?|sauce teriyaki|sauce yakitori|sauce worcestershire\b', '11104', 0),
    (r'\bgermes de soja|soja frais\b', '20530', 0),
    (r'\b(cerfeuil|sauge|herbes hachees|genievre|sarriette|marjolaine|origan)\b', '11060', 0),
    (r'\b(crozets?|cannellonis?|canneloni|ravioles?)\b', '9810', 0),
    (r'\b(julienne de legumes|legumes)\b', '20009', 0),
    (r'\b(cognac|armagnac|calvados|whisky|porto|madere|marsala|pastis|liqueur|'
     r'eau de vie|kirsch|grand marnier|vodka)\b', '1023', 0),
    (r'\brhum\b', '1004', 0),
]

# Sans poids par pièce connu : 100 g, ou 2 g pour une épice ou un condiment (codes 11…).
# Sans nombre ni unité (« crème fraîche », « thym ») : une pièce, ou 50 g / 2 g en vrac.
PIECE_DEFAUT, PIECE_EPICE, VRAC = 100, 2, 50
PREFIXE_EPICE = '11'
# Masse maximale par produit : une boîte de concentré de tomates fait 70 à 140 g.
PLAFONDS = {'20268': 140}

# Le détail par étape de quelques produits ne correspond pas à leur total (agriculture
# nulle, transformation des centaines de fois trop forte) : on reprend la répartition
# d'un produit proche, ramenée à leur total.
ETAPES_SUBSTITUT = {
    '20059': '20031',  # Épinard, cru → Laitue, crue
    '20064': '20009',  # Navet, pelé, cru → Carotte, crue
    '20072': '20173',  # Petits pois, crus → Pois mange-tout, cru
}
# Écart toléré entre la somme des étapes et le total de la synthèse.
ECART_ETAPES = 0.2


def etapes(agb: dict, code: str) -> list:
    """Les six étapes en kg CO2e/kg, ramenées au total de la synthèse."""
    source = agb[ETAPES_SUBSTITUT.get(code, code)]
    somme = sum(source['etapes'])
    assert abs(somme - source['co2']) <= ECART_ETAPES * source['co2'], \
        f'détail par étape incohérent pour {code} ({agb[code]["nom"]}) : ajouter un substitut'
    return [round(v * agb[code]['co2'] / somme, 4) for v in source['etapes']]


def produit(texte: str):
    """(code, grammes par pièce, texte reconnu) de la règle trouvée le plus tôt, puis la plus longue."""
    meilleur = None
    for motif, code, piece in REGLES:
        m = re.search(motif, texte)
        if m and (meilleur is None or (m.start(), -(m.end() - m.start())) < meilleur[0]):
            meilleur = ((m.start(), -(m.end() - m.start())), code, piece, m.group())
    return None if meilleur is None else meilleur[1:]


def cle_produit(ingredient) -> str:
    """Produit d'un ingrédient : son code Agribalyse, suivi du code Ciqual s'il diffère."""
    agribalyse, ciqual = ingredient.agribalyse, ingredient.ciqual
    return agribalyse if SUBSTITUTS.get(agribalyse, agribalyse) == ciqual else f'{agribalyse}-{ciqual}'


def regles_des_ingredients(ingredients: list) -> list:
    """Règles des ingrédients que REGLES ne reconnaît pas déjà, en entier et sous le même produit."""
    regles = []
    for i in ingredients:
        for expression in i.expressions:
            texte = norm(expression)
            code, piece, reconnu = produit(texte) or (None, 0, '')
            # « tranche de jambon » l'emporterait sur le « jambon cru » d'une tranche.
            if texte == 'tranche de jambon':
                continue
            if code != cle_produit(i) or reconnu != texte:
                # Un morceau ne prend pas le poids par pièce de l'animal.
                if re.match(MORCEAUX, texte):
                    piece = 0
                regles.append((rf'\b{motif(expression)}', cle_produit(i), piece))
    return regles


INGREDIENTS = lire_ingredients()
# En tête : à longueur égale, l'ingrédient du fichier passe avant la règle générale.
REGLES = regles_des_ingredients(INGREDIENTS) + REGLES
POIDS = sorted(lire_table(TABLE) + poids_des_ingredients(INGREDIENTS), key=lambda p: -p.longueur)


def _position(texte: str, code: str) -> int:
    debuts = [m.start() for motif, c, _ in REGLES if c == code for m in [re.search(motif, texte)] if m]
    return min(debuts) if debuts else len(texte)


def analyser(nom: str):
    """None (produit inconnu), 0 (négligeable), 'poids_inconnu' (viande) ou (code, brut, net)."""
    t = quantite_simple(norm(nom))
    p = principal(t)
    # « 1 bouillon de poule » : le mot négligeable vient avant le produit, la ligne l'est.
    neg = NEGLIGEABLE.search(p)
    trouve = produit(p) or produit(t)
    if neg and (trouve is None or neg.start() <= _position(p, trouve[0])):
        return 0
    if trouve is None:
        # « 1 canette » : sans cette viande, l'estimation du plat serait trompeuse.
        viande = re.search(ANIMAUX, p) and not re.search(SANS_VIANDE, p)
        return 'poids_inconnu' if viande else None
    code, piece, regle = trouve
    epice = code.startswith(PREFIXE_EPICE)
    poids = peser(t, regle, piece, PIECE_EPICE if epice else PIECE_DEFAUT,
                  PIECE_EPICE if epice else VRAC, POIDS)
    if poids is None:
        return 'poids_inconnu'
    plafond = PLAFONDS.get(code, float('inf'))
    return code, min(poids[0], plafond), min(poids[1], plafond)


def main() -> None:
    agb = {x['code']: x for x in json.loads((SCRIPTS / 'agribalyse4_climat.json').read_text(encoding='utf-8'))}
    codes = sorted({code for _, code, _ in REGLES})
    for code in codes:
        assert code.split('-')[0] in agb, f'code AGB inconnu : {code}'

    sortie = ROOT / 'assets' / 'data' / 'carbone.json'
    sortie.write_text(json.dumps({
        'source': 'ADEME, AGRIBALYSE 4 - Synthèse, changement climatique en kg CO2e/kg (licence ouverte)',
        'etapes': ['Agriculture', 'Transformation', 'Emballage', 'Transport',
                   'Supermarché et distribution', 'Consommation'],
        'produits': {c: {'nom': agb[a]['nom'], 'co2': agb[a]['co2'], 'etapes': etapes(agb, a)}
                     for c in codes for a in [c.split('-')[0]]},
        'negligeable': NEGLIGEABLE.pattern,
        'regles': [[motif, code, piece] for motif, code, piece in REGLES],
        'unites': [list(u) for u in PHYSIQUES],
        'piece_defaut': PIECE_DEFAUT, 'piece_epice': PIECE_EPICE, 'vrac': VRAC,
        'prefixe_epice': PREFIXE_EPICE, 'plafonds': PLAFONDS,
        # Poids de data/ingredients.csv et data/poids_ingredients.csv : [motif, brut, net, entier, mesure],
        # l'expression la plus longue d'abord.
        'poids': [[p.motif, p.brut, p.net, p.entier, p.mesure] for p in POIDS],
        'nombre_max': NOMBRE_MAX,
        'filet': list(FILET), 'morceaux': MORCEAUX, 'animaux': ANIMAUX, 'sans_os': SANS_OS,
        'sans_viande': SANS_VIANDE,
    }, ensure_ascii=False, indent=1) + '\n', encoding='utf-8')
    print(f'{sortie.relative_to(ROOT)} : {len(REGLES)} règles, {len(POIDS)} poids')

    source = ROOT / 'BDD' / 'DIM' / 'DIM_INGREDIENTS.csv'
    if not source.exists():
        print('BDD/ absent : base actuelle non classée')
        return
    lignes = list(csv.DictReader(open(source, encoding='utf-8')))
    usage = Counter(r['ingredient_id'] for r in
                    csv.DictReader(open(ROOT / 'BDD' / 'FACT' / 'FACT_INGREDIENTS_RECETTE.csv', encoding='utf-8')))
    attendu, inconnus = {}, Counter()
    for row in lignes:
        res = analyser(row['nom_ingredient'])
        if res is None or res == 'poids_inconnu':
            inconnus[row['nom_ingredient']] += usage[row['ingredient_id']]
            attendu[row['nom_ingredient']] = None
        else:
            attendu[row['nom_ingredient']] = 0 if res == 0 else [round(res[1], 3), res[0]]
    (ROOT / 'BDD' / 'attendu_carbone.json').write_text(
        json.dumps(attendu, ensure_ascii=False, indent=0) + '\n', encoding='utf-8')

    print(f'base actuelle : {len(lignes)} ingrédients, '
          f'{sum(1 for v in attendu.values() if v)} reliés, '
          f'{sum(1 for v in attendu.values() if v == 0)} négligeables, {len(inconnus)} inconnus')
    if '--rapport' in sys.argv:
        for nom, n in inconnus.most_common():
            print(f'  ? {n:3d}  {nom}')


if __name__ == '__main__':
    main()
