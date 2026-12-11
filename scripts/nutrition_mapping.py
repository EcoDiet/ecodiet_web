"""Valeurs nutritionnelles des ingrédients, d'après la table Ciqual 2025 (ANSES).

Source : ANSES, Table de composition nutritionnelle des aliments Ciqual 2025
(doi:10.57745/RDMHWY, licence ouverte Etalab 2.0), fichier
« Table Ciqual 2025_FR_2025_11_03.xlsx ».

Le score santé réutilise la reconnaissance des ingrédients du score carbone
(assets/data/carbone.json : une ligne « 200 g de farine » donne un code produit
et une masse). Les codes Agribalyse sont ceux de Ciqual ; quelques-uns ont changé
en 2025 ou désignent une variante Agribalyse (« _1 ») : SUBSTITUTS donne alors
l'aliment Ciqual retenu.

Le sel et les bouillons, ignorés par le score carbone (ils ne pèsent rien en CO2),
comptent beaucoup pour la santé : EXTRAS ajoute des règles pour eux.

Les vitamines et minéraux (MICRO) servent à la carte « Vitamines et minéraux » de
la fiche recette ; ils ne comptent pas dans le score santé.

Deux étapes :
  1. Avec --ciqual <fichier.xlsx> : extrait de la table les aliments utiles et les
     fige dans scripts/ciqual2025_extrait.json (versionné, comme l'extrait Agribalyse).
  2. Toujours : écrit assets/data/nutrition.json à partir de l'extrait.

Usage : python3 scripts/nutrition_mapping.py [--ciqual Table_Ciqual_2025.xlsx]
"""

import json
import re
import sys
import unicodedata
import xml.etree.ElementTree as ET
import zipfile
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parent
ROOT = SCRIPTS.parent
EXTRAIT = SCRIPTS / 'ciqual2025_extrait.json'
CARBONE = ROOT / 'assets' / 'data' / 'carbone.json'
SORTIE = ROOT / 'assets' / 'data' / 'nutrition.json'

# Code du score carbone -> aliment Ciqual 2025 équivalent.
SUBSTITUTS = {
    '13025_1': '13025',  # Mangue importée par bateau -> Mangue, crue
    '13107': '13397',    # Poire, pulpe, crue -> Poire, chair, crue (aliment moyen)
    '13112': '13395',    # Raisin, cru -> Raisin cru (aliment moyen)
    '16615': '16590',    # Margarine 80 % MG, doux -> Matière grasse tartinable > 62 %, doux
    '20047_1': '20385',  # Tomate, crue -> Tomate sans précision, crue (aliment moyen)
    '20061_1': '20061',  # Haricot vert, cru
    '20073': '20282',    # Asperge, pelée, crue -> Asperge blanche ou violette, pelée, crue
    '20504': '20359',    # Lentille, sèche -> Lentille, sèche (aliment moyen)
    '23421': '23420',    # Pâte feuilletée, surgelée, crue -> Pâte feuilletée, crue
    '26187': '26700',    # Anchois commun, mariné -> Anchois, filets, marinés (aliment moyen)
    '28003': '28300',    # Porc, longe, crue -> Porc, rôti cru
    '7815_1': '7815',    # Tortilla souple à base de blé
}

# Produits que le score carbone range sous un code voisin (même impact carbone),
# mais dont les valeurs nutritionnelles diffèrent beaucoup, surtout pour le sel.
# (code du score carbone, motif sur le texte normalisé, code Ciqual retenu)
REMPLACEMENTS = [
    # Absente de Ciqual ; sucre et sel proches du ketchup, bien moins salée que le soja.
    ('11104', r'\bsauce worcestershire\b', '11008'),
    ('11104', r'\bsauce (d )?huitres?|sauce teriyaki|sauce yakitori\b', '11216'),
]

# Règles propres au score santé, pour des lignes que le score carbone ignore.
# (motif sur le texte normalisé, code Ciqual, grammes par pièce, facteur liquide)
# Le facteur liquide s'applique quand la quantité est un volume (« 50 cl de
# bouillon ») : on compte l'équivalent en bouillon déshydraté, 1 cube de 10 g
# pour 50 cl, soit 2 g pour 100 ml. Sans quantité, « sel » compte 2 g.
EXTRAS = [
    (r'\b(bouillons?|kub)\b.*\b(volaille|poule|poulet|dinde)\b|\bfond (blanc )?de volaille\b',
     '11174', 10, 0.02),
    (r'\b(bouillons?|kub)\b.*\blegumes?\b|\bfond de legumes\b', '11041', 10, 0.02),
    (r'\b(fumet|court[- ]bouillon)\b|\bfond de poisson\b', '11172', 10, 0.02),
    # « fond de tarte » n'est pas un bouillon : seuls les fonds de sauce comptent.
    (r'\b(bouillons?|kub)\b|\bfond (de veau|de boeuf|brun|blanc|de gibier)\b', '11001', 10, 0.02),
    (r'\b(sel|gros sel|fleur de sel|sel fin)\b', '11058', 2, 1),
]

# Plafonds par ligne (grammes) : une « cuillère à soupe de gros sel » sert
# surtout à saler l'eau des pâtes, qu'on jette.
PLAFONDS = {'11058': 5, '11174': 30, '11041': 30, '11172': 30, '11001': 30}

# Sous-groupes Ciqual comptés comme « fruits, légumes et légumineuses » par le
# Nutri-Score 2023 (ni pommes de terre, ni fruits à coque, ni huiles).
SOUS_GROUPES_FLL = {'0201', '0203', '0204'}

# Aliments rangés ailleurs par Ciqual mais qui sont des légumes ou des fruits.
FLL_EN_PLUS = {
    '25604',  # salade verte (rangée dans « salades composées et crudités »)
}

# Colonnes de la table Ciqual 2025 (feuille unique, en-têtes sur plusieurs lignes).
COLONNES = {
    'kj': 'Energie, Règlement UE N° 1169 2011 (kJ 100 g)',
    'kcal': 'Energie, Règlement UE N° 1169 2011 (kcal 100 g)',
    'proteines': 'Protéines, N x facteur de Jones (g 100 g)',
    'glucides': 'Glucides (g 100 g)',
    'lipides': 'Lipides (g 100 g)',
    'sucres': 'Sucres (g 100 g)',
    'fibres': 'Fibres alimentaires (g 100 g)',
    'ags': 'AG saturés (g 100 g)',
    'sel': 'Sel chlorure de sodium (g 100 g)',
    'calcium_mg': 'Calcium (mg 100 g)',
    'fer_mg': 'Fer (mg 100 g)',
    'magnesium_mg': 'Magnésium (mg 100 g)',
    'potassium_mg': 'Potassium (mg 100 g)',
    'vitamine_c_mg': 'Vitamine C (mg 100 g)',
    'vitamine_d_ug': 'Vitamine D (µg 100 g)',
    'folates_ug': 'Vitamine B9 ou Folates totaux (µg 100 g)',
    'folates_dfe_ug': 'Vitamine B9 ou Folates totaux, équivalents folates alimentaires, DFE (µg 100 g)',
    'phosphore_mg': 'Phosphore (mg 100 g)',
    'zinc_mg': 'Zinc (mg 100 g)',
    'cuivre_mg': 'Cuivre (mg 100 g)',
    'iode_ug': 'Iode (µg 100 g)',
    'selenium_ug': 'Sélénium (µg 100 g)',
    'vitamine_a_ug': 'Activité vitaminique A, équivalents rétinol (µg 100 g)',
    'vitamine_b1_mg': 'Vitamine B1 ou Thiamine (mg 100 g)',
    'vitamine_b2_mg': 'Vitamine B2 ou Riboflavine (mg 100 g)',
    'vitamine_b3_mg': 'Vitamine B3 ou PP ou Niacine (mg 100 g)',
    'vitamine_b6_mg': 'Vitamine B6 (mg 100 g)',
    'vitamine_b12_ug': 'Vitamine B12 (µg 100 g)',
    'vitamine_k1_ug': 'Vitamine K1 (µg 100 g)',
}

# Vitamines et minéraux écrits dans nutrition.json (clé de l'appli -> colonne
# de l'extrait, unité comprise). Une valeur que Ciqual ne donne pas (« - ») est
# omise : l'appli ne la compte pas comme 0 mais comme inconnue. La vitamine E
# (connue pour moins d'un aliment sur six) et la vitamine K2 sont laissées de côté.
MICRO = {
    'calcium': 'calcium_mg',
    'fer': 'fer_mg',
    'magnesium': 'magnesium_mg',
    'phosphore': 'phosphore_mg',
    'potassium': 'potassium_mg',
    'zinc': 'zinc_mg',
    'cuivre': 'cuivre_mg',
    'iode': 'iode_ug',
    'selenium': 'selenium_ug',
    'vitamineA': 'vitamine_a_ug',
    'vitamineB1': 'vitamine_b1_mg',
    'vitamineB2': 'vitamine_b2_mg',
    'vitamineB3': 'vitamine_b3_mg',
    'vitamineB6': 'vitamine_b6_mg',
    'vitamineB9': 'folates_ug',
    'vitamineB12': 'vitamine_b12_ug',
    'vitamineC': 'vitamine_c_mg',
    'vitamineD': 'vitamine_d_ug',
    'vitamineK': 'vitamine_k1_ug',
}


# Vitamines et minéraux que Ciqual n'a pas mesurés pour un aliment : pris, un à
# un, chez un aliment proche qui les a (le premier de la liste qui les donne).
# Les valeurs mesurées de l'aliment lui-même ne changent jamais. On préfère un
# aliment cru ; à défaut (merguez, pâte à pizza, crevette), sa version cuite.
COMPLEMENTS = {
    '30110': ['30105', '30051', '30746'],  # Saucisse de Toulouse crue -> saucisse de Montbéliard à cuire, chair à saucisse pur porc, saucisse cocktail
    '30050': ['30051', '30105', '30746'],  # Chair à saucisse crue -> chair à saucisse pur porc crue
    '30315': ['30300', '30350'],  # Chorizo -> saucisson sec, salami
    '30134': ['30742'],           # Saucisse de Francfort -> saucisse de Strasbourg à cuire
    '30150': ['30155'],           # Merguez crue -> merguez bœuf et mouton cuite
    '36203': ['36204'],           # Canard, cuisse avec peau -> canard, viande et peau crues
    '36206': ['36204'],           # Canard, magret -> canard, viande et peau crues
    '28910': ['28900'],           # Jambon cuit, choix -> jambon cuit, supérieur
    '28811': ['28800', '28801'],  # Jambon de Bayonne -> jambon cru
    '28300': ['28001'],           # Porc, rôti cru -> porc, épaule crue
    '21502': ['21504'],           # Agneau, gigot cru -> agneau, épaule crue
    '6202': ['6254'],             # Bœuf, macreuse crue -> steak haché 15 % MG cru
    '6560': ['6522'],             # Veau, épaule crue -> veau, noix crue
    '6521': ['6522'],             # Veau, escalope crue -> veau, noix crue
    '36019': ['36023'],           # Poulet, haut de cuisse cru -> poulet, aile crue
    '36304': ['36301'],           # Dinde, escalope crue -> dinde, viande crue
    '10045': ['10003'],           # Saint-Jacques, noix crue -> noix et corail crus
    '10021': ['10007'],           # Crevette crue -> crevette cuite
    '26076': ['26064'],           # Thon germon cru -> thon albacore cru
    '26043': ['26125'],           # Cabillaud cru -> cabillaud du Pacifique cru
    '26134': ['26006'],           # Lieu noir cru -> lieu d'Alaska cru
    '27008': ['27009'],           # Truite fario crue -> truite arc-en-ciel crue
    '12758': ['12771'],           # Tomme de vache -> tomme de Savoie
    '12045': ['12743', '12720'],  # Reblochon -> morbier (pâte pressée non cuite)
    '12110': ['12115'],           # Comté -> emmental (pâte pressée cuite)
    '12300': ['12303'],           # Fromage fondu en tranches -> en portions, non enrichi
    '4008': ['4002'],             # Pomme de terre crue -> cuite au four (sélénium écarté)
    '20385': ['20172'],           # Tomate crue -> tomate cerise crue
    '20260': ['20169'],           # Coulis de tomate -> tomate, chair, appertisée
    '20268': ['20068'],           # Double concentré de tomate -> concentré de tomate
    '20128': ['20139'],           # Courge musquée crue -> courge crue
    '20041': ['20085'],           # Poivron cru -> poivron vert cru
    '20524': ['20503'],           # Haricot rouge en conserve -> haricot rouge cuit à l'eau
    '13147': ['13184'],           # Olives farcies -> olive (aliment moyen)
    '9435': ['9436'],             # Farine T65 -> farine T55
    '9810': ['9811'],             # Pâtes sèches crues -> pâtes cuites (pour la vitamine A, nulle)
    '37001': ['96778'],           # Pâte à pizza crue -> pâte à pizza cuite
    '23420': ['23399', '23416'],  # Pâte feuilletée crue -> pâte brisée cuite
    '7815': ['9436'],             # Tortilla de blé -> farine T55
    '7001': ['9436'],             # Pain blanc -> farine T55 (vitamine B12, nulle)
    '38105': ['38417'],           # Chips de maïs aromatisées -> nature
    '20517': ['20500'],           # Fève fraîche crue -> fève cuite à l'eau
    '5000': ['5001'],             # Bière brune -> bière « cœur de marché »
}
# Ingrédients précis de data/ingredients.csv -> l'aliment général qui les représentait.
COMPLEMENTS |= {
    '2013': ['13034'],  # Jus d'orange, frais -> Orange, chair sans peau, sans pépins, crue
    '5001': ['5000', '5001'],  # Bière "coeur de marché" (4-5° alcool) -> Bière brune
    '6001': ['6202', '6254'],  # Boeuf, côte crue -> Boeuf, boule de macreuse crue
    '6103': ['6202', '6254'],  # Boeuf, entrecôte crue -> Boeuf, boule de macreuse crue
    '6140': ['6202', '6254'],  # Boeuf, joue crue -> Boeuf, boule de macreuse crue
    '6206': ['6202', '6254'],  # Boeuf, rumsteck cru -> Boeuf, boule de macreuse crue
    '6212': ['6202', '6254'],  # Boeuf, bavette d'aloyau crue -> Boeuf, boule de macreuse crue
    '6231': ['6202', '6254'],  # Boeuf, à bourguignon ou pot-au-feu, cru -> Boeuf, boule de macreuse crue
    '6311': ['6202', '6254'],  # Boeuf, queue crue -> Boeuf, boule de macreuse crue
    '6530': ['28300', '28001'],  # Veau, filet cru -> Porc, rôti cru
    '6550': ['6560', '6522'],  # Veau, rôti cru -> Veau, épaule crue
    '6580': ['6560', '6522'],  # Veau, pied cru -> Veau, épaule crue
    '7110': ['7001', '9436'],  # Pain complet ou intégral (à la farine T150) -> Pain blanc (par ex. : baguette, boule…)
    '7255': ['7001', '9436'],  # Pain aux céréales et/ou graines -> Pain blanc (par ex. : baguette, boule…)
    '8550': ['30110', '30105', '30051', '30746'],  # Andouillette, à cuire -> Saucisse de Toulouse crue
    '10011': ['10014'],  # Huître, sans précision, crue -> Moule commune, crue
    '11004': ['13147', '13184'],  # Cornichon, au vinaigre -> Olives vertes, fourrées ou farcies (anchois, poivr
    '12051': ['12001'],  # Mont d'or ou vacherin du Haut-Doubs (produit en France) ou v -> Camembert, sans précision sur le type de lait (pas
    '12812': ['12114'],  # Fromage de chèvre bûche -> Gruyère, sans précision (origine France ou Suisse)
    '13038': ['13039'],  # Compote de pomme, préemballée -> Pomme, chair et peau, crue
    '13067': ['13009'],  # Citron vert ou lime, chair sans peau, sans pépins, cru -> Citron, chair sans peau, sans pépins, cru
    '14002': ['6202', '6254'],  # Sanglier, viande crue -> Boeuf, boule de macreuse crue
    '14005': ['6202', '6254'],  # Chevreuil, viande crue -> Boeuf, boule de macreuse crue
    '15007': ['18041'],  # Noix de coco, chair, sèche -> Lait de coco
    '15013': ['19410'],  # Crème de marron ou confiture de châtaigne, préemballée -> Crème 30% MG, épaisse, rayon frais
    '19023': ['19041'],  # Lait entier, UHT -> Lait demi-écrémé, UHT
    '19584': ['19646'],  # Mascarpone -> Fromage blanc, nature, 2-3% MG
    '20183': ['20530'],  # Graine germée de haricot mungo ou pousse de "soja", crue -> Haricot mungo, sec
    '22001': ['22000'],  # Oeuf, blanc (blanc d'oeuf), cru -> Oeuf cru
    '22002': ['22000'],  # Oeuf, jaune (jaune d'oeuf), cru -> Oeuf cru
    '26058': ['26043', '26125'],  # Sole, crue -> Cabillaud, cru
    '26088': ['26043', '26125'],  # Dorade royale ou daurade ou vraie daurade, élevage, crue -> Cabillaud, cru
    '26095': ['26043', '26125'],  # Merlan, cru -> Cabillaud, cru
    '26129': ['26043', '26125'],  # Lieu jaune ou colin, cru -> Cabillaud, cru
    '28100': ['28300', '28001'],  # Porc, côte crue -> Porc, rôti cru
    '28204': ['28300', '28001'],  # Porc, filet mignon cru -> Porc, rôti cru
    '28302': ['28300', '28001'],  # Porc, échine crue -> Porc, rôti cru
    '28400': ['28300', '28001'],  # Porc, travers cru -> Porc, rôti cru
    '28474': ['28300', '28001'],  # Porc, jambonneau arrière, découenné, dégraisssé, désossé, cr -> Porc, rôti cru
    '28477': ['28300', '28001'],  # Porc, palette, découennée, dégraissée, désossée, crue -> Porc, rôti cru
    '28480': ['28300', '28001'],  # Porc, rôti filet avec chaînette, cru -> Porc, rôti cru
    '28502': ['28720'],  # Poitrine de porc en salaison, fumée, crue -> Lardon fumé, cru
    '30104': ['30110', '30105', '30051', '30746'],  # Saucisse de Morteau -> Saucisse de Toulouse crue
    '30115': ['30110', '30105', '30051', '30746'],  # Chipolata crue -> Saucisse de Toulouse crue
    '36001': ['36016'],  # Poule, viande crue -> Poulet, viande et peau crues
    '36002': ['36019', '36023'],  # Poulet, cuisse, viande et peau crue -> Poulet, haut de cuisse, viande crue
    '36020': ['36016'],  # Poulet éviscéré sans abats, cru -> Poulet, viande et peau crues
    '36022': ['36016'],  # Poulet, pilon cru -> Poulet, viande et peau crues
    '36101': ['36102'],  # Caille, viande crue -> Caille, viande et peau cuites
    '36201': ['36203', '36204'],  # Canard, viande crue -> Canard, cuisse avec peau, sans os, crue
    '36301': ['36304', '36301'],  # Dinde, viande crue -> Dinde, escalope crue
    '36307': ['36304', '36301'],  # Dinde, cuisse, viande crue -> Dinde, escalope crue
    '36700': ['36016'],  # Pintade, viande crue -> Poulet, viande et peau crues
    '36703': ['36016'],  # Pintade, cuisse crue -> Poulet, viande et peau crues
    '40052': ['6202', '6254'],  # Coeur, boeuf, cru -> Boeuf, boule de macreuse crue
    '40054': ['36203', '36204'],  # Coeur, poulet, cru -> Canard, cuisse avec peau, sans os, crue
    '40108': ['36016'],  # Foie, volaille, cru -> Poulet, viande et peau crues
    '40119': ['28300', '28001'],  # Foie, porc, cru -> Porc, rôti cru
    '40204': ['40202'],  # Langue, veau, crue -> Langue, boeuf, crue
    '40205': ['40202'],  # Langue, porc, crue -> Langue, boeuf, crue
    '40404': ['28300', '28001'],  # Rognon, porc, cru -> Porc, rôti cru
}

# Les végétaux ne contiennent pas de vitamine B12, et presque pas de vitamine D
# (sauf quelques champignons et algues) : non mesurées, elles comptent 0 pour les
# légumes, légumineuses, fruits, fruits à coque et graines.
SOUS_GROUPES_VEGETAUX = {'0201', '0203', '0204', '0205'}
ABSENTES_DES_VEGETAUX = ('vitamineB12', 'vitamineD')


# Colonnes de vitamines et minéraux : une valeur « < 20 » (non détectée sous un
# seuil de 20) y compte 0, pas 10. Sinon, avec un seuil de 20 µg pour le
# sélénium (VNR 55 µg), tout aliment non dosé deviendrait « source de sélénium ».
COLONNES_MICRO = set(MICRO.values()) | {'folates_dfe_ug'}

# Valeurs de Ciqual écartées comme aberrantes, remplacées via COMPLEMENTS.
ABERRANTES = {
    # 22,9 µg pour 100 g, contre 1,0 à 1,1 pour la pomme de terre cuite au four
    # ou à l'eau, et moins de 1 µg dans les autres tables : la pomme de terre,
    # présente dans des dizaines de recettes, les rendait « riches en sélénium ».
    '4008': ['selenium'],
}


def micronutriments(a):
    """Vitamines et minéraux connus d'un aliment de l'extrait."""
    valeurs = {cle: a.get(colonne) for cle, colonne in MICRO.items()}
    # Ciqual donne les folates soit en total, soit en équivalents (DFE), qui
    # coïncident pour les aliments sans acide folique ajouté.
    if valeurs['vitamineB9'] is None:
        valeurs['vitamineB9'] = a.get('folates_dfe_ug')
    return {cle: v for cle, v in valeurs.items() if v is not None}


def micronutriments_completes(ciqual, extrait):
    """Valeurs mesurées, complétées par COMPLEMENTS et les zéros des végétaux."""
    a = extrait[ciqual]
    valeurs = micronutriments(a)
    for cle in ABERRANTES.get(ciqual, []):
        valeurs.pop(cle, None)
    for proche in COMPLEMENTS.get(ciqual, []):
        for cle, v in micronutriments(extrait[proche]).items():
            valeurs.setdefault(cle, v)
    if a['sous_groupe'] in SOUS_GROUPES_VEGETAUX:
        for cle in ABSENTES_DES_VEGETAUX:
            valeurs.setdefault(cle, 0.0)
    return {cle: valeurs[cle] for cle in MICRO if cle in valeurs}

NS = '{http://schemas.openxmlformats.org/spreadsheetml/2006/main}'


def lire_xlsx(chemin):
    """Lignes de la première feuille d'un .xlsx, avec la seule bibliothèque standard."""
    z = zipfile.ZipFile(chemin)
    partagees = []
    if 'xl/sharedStrings.xml' in z.namelist():
        for si in ET.fromstring(z.read('xl/sharedStrings.xml')).iter(NS + 'si'):
            partagees.append(''.join(t.text or '' for t in si.iter(NS + 't')))
    lignes = []
    for row in ET.fromstring(z.read('xl/worksheets/sheet1.xml')).iter(NS + 'row'):
        cellules = {}
        for c in row.iter(NS + 'c'):
            lettres = re.match(r'[A-Z]+', c.get('r')).group(0)
            index = 0
            for ch in lettres:
                index = index * 26 + ord(ch) - 64
            v = c.find(NS + 'v')
            if c.get('t') == 's' and v is not None:
                valeur = partagees[int(v.text)]
            elif c.get('t') == 'inlineStr':
                valeur = ''.join(t.text or '' for t in c.iter(NS + 't'))
            else:
                valeur = v.text if v is not None else None
            cellules[index - 1] = valeur
        if cellules:
            lignes.append([cellules.get(i) for i in range(max(cellules) + 1)])
    return lignes


def nombre(texte, inferieur=0.5):
    """« 12,5 » -> 12.5 ; « traces » -> 0 ; « < 0,5 » -> 0.25 ; « - » ou vide -> None.

    « < x » (sous le seuil de détection) vaut x × inferieur : la moitié du seuil
    pour l'énergie et les macronutriments, 0 pour les vitamines et minéraux
    (voir COLONNES_MICRO).
    """
    if texte is None:
        return None
    t = texte.strip().replace(',', '.')
    if t in ('', '-'):
        return None
    if t == 'traces':
        return 0.0
    if t.startswith('<'):
        return round(float(t[1:].strip()) * inferieur, 4)
    return float(t)


def code_ciqual(code):
    """Aliment Ciqual d'un produit de carbone.json (« 6202-14002 » : le second code)."""
    return code.split('-')[1] if '-' in code else SUBSTITUTS.get(code, code)


def codes_utiles():
    carbone = json.loads(CARBONE.read_text(encoding='utf-8'))
    codes = {code_ciqual(c) for c in carbone['produits']}
    codes |= {code for _, code, _, _ in EXTRAS}
    codes |= {code for _, _, code in REMPLACEMENTS}
    codes |= {code for proches in COMPLEMENTS.values() for code in proches}
    return carbone, codes


def extraire(chemin_xlsx):
    lignes = lire_xlsx(chemin_xlsx)
    entetes = [' '.join((h or '').split()) for h in lignes[0]]
    index = {cle: entetes.index(nom) for cle, nom in COLONNES.items()}
    i_code, i_nom, i_ssgrp = (entetes.index(n) for n in ('alim_code', 'alim_nom_fr', 'alim_ssgrp_code'))
    _, codes = codes_utiles()
    aliments = {}
    for ligne in lignes[1:]:
        code = ligne[i_code] if i_code < len(ligne) else None
        if code not in codes:
            continue
        valeurs = {cle: nombre(ligne[i] if i < len(ligne) else None,
                               0 if cle in COLONNES_MICRO else 0.5)
                   for cle, i in index.items()}
        aliments[code] = {
            'nom': ' '.join((ligne[i_nom] or '').split()),
            'sous_groupe': ligne[i_ssgrp],
            **valeurs,
        }
    manquants = sorted(codes - aliments.keys())
    if manquants:
        sys.exit(f'Codes absents de la table Ciqual : {manquants}')
    EXTRAIT.write_text(json.dumps({
        'source': 'ANSES, Table de composition nutritionnelle des aliments Ciqual 2025 '
                  '(doi:10.57745/RDMHWY, licence ouverte Etalab 2.0), valeurs pour 100 g. '
                  '« traces » = 0, « < x » = x/2 (vitamines et minéraux : 0), « - » = null.',
        'aliments': dict(sorted(aliments.items(), key=lambda kv: int(re.sub(r'\D', '', kv[0])))),
    }, ensure_ascii=False, indent=1) + '\n', encoding='utf-8')
    print(f'{len(aliments)} aliments extraits dans {EXTRAIT.relative_to(ROOT)}')


def kilojoules(a):
    """Énergie en kJ : valeur réglementaire, sinon convertie, sinon recalculée."""
    if a['kj'] is not None:
        return a['kj']
    if a['kcal'] is not None:
        return round(a['kcal'] * 4.184, 1)
    p, g, l, f = (a[k] or 0 for k in ('proteines', 'glucides', 'lipides', 'fibres'))
    return round(17 * p + 17 * g + 37 * l + 8 * f, 1)


def construire():
    carbone, _ = codes_utiles()
    extrait = json.loads(EXTRAIT.read_text(encoding='utf-8'))['aliments']
    produits = {}
    lacunes = []
    for code in (list(carbone['produits']) + [c for _, c, _, _ in EXTRAS]
                 + [c for _, _, c in REMPLACEMENTS]):
        ciqual = code_ciqual(code)
        a = extrait[ciqual]
        for cle in ('sucres', 'ags', 'sel', 'proteines', 'fibres'):
            if a[cle] is None:
                lacunes.append(f'{code} {a["nom"]} : {cle}')
        produits[code] = {
            'nom': a['nom'],
            'ciqual': ciqual,
            'fll': a['sous_groupe'] in SOUS_GROUPES_FLL or ciqual in FLL_EN_PLUS,
            'kj': kilojoules(a),
            'kcal': a['kcal'] if a['kcal'] is not None else round(kilojoules(a) / 4.184, 1),
            # Valeur non mesurée : comptée 0 (liste affichée ci-dessous).
            **{cle: a[cle] or 0 for cle in (
                'proteines', 'glucides', 'lipides', 'sucres', 'fibres', 'ags', 'sel')},
            # Unités : mg, sauf iode, sélénium et vitamines A, B9, B12, D, K en µg.
            'micro': micronutriments_completes(ciqual, extrait),
        }
    SORTIE.write_text(json.dumps({
        'source': 'ANSES, Table Ciqual 2025 (licence ouverte Etalab 2.0), valeurs pour 100 g ; '
                  'produits reconnus par carbone.json, plus le sel et les bouillons.',
        'produits': produits,
        'extras': [[motif, code, piece, liquide] for motif, code, piece, liquide in EXTRAS],
        'remplacements': [list(r) for r in REMPLACEMENTS],
        'plafonds': PLAFONDS,
    }, ensure_ascii=False, separators=(',', ':')) + '\n', encoding='utf-8')
    print(f'{len(produits)} produits écrits dans {SORTIE.relative_to(ROOT)}')
    if lacunes:
        print(f'{len(lacunes)} valeurs non mesurées par Ciqual, comptées 0 :')
        for l in lacunes:
            print('  ', l)


if __name__ == '__main__':
    if '--ciqual' in sys.argv:
        extraire(sys.argv[sys.argv.index('--ciqual') + 1])
    construire()
