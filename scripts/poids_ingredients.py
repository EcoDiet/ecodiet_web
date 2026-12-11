"""Poids des ingrédients qui ne sont pas en grammes, d'après data/poids_ingredients.csv.

« 4 cuisses de lapin » : la table donne 225 g par cuisse avec os (poids brut, pour le
carbone) et 195 g sans os (poids net, pour les macros).

Le CSV s'ouvre dans un tableur. Après une modification, lancer
`python3 scripts/generer_ingredients.py`, qui le vérifie et le recopie dans
assets/data/carbone.json. L'app refait le même choix de poids dans
lib/services/ingredient_weight.dart : toute modification de la logique doit y être
reportée (test/fixtures/poids_cas.json vérifie les deux).
"""

import csv
import math
import re
from collections import namedtuple
from pathlib import Path

from ingredients import CENT_GRAMMES, motif, nombre
from texte_ingredient import norm, principal

TABLE = Path(__file__).resolve().parent.parent / 'data' / 'poids_ingredients.csv'
COLONNES = ['ingredient', 'piece', 'expressions', 'poids_brut_g', 'poids_net_g', 'source', 'statut']
STATUTS = {'source', 'estime', 'a_verifier'}

# motif : regex sur le texte normalisé, sans ancre. entier : la pièce entière, pas un
# morceau. mesure : valeur générale d'une mesure de cuisine (ingrédient « * »).
Poids = namedtuple('Poids', 'motif longueur brut net entier mesure')


def lire_table(chemin: Path) -> list:
    """Les poids de la table, l'expression la plus longue d'abord.

    Accepte les séparateurs « ; » et « , » et la virgule décimale (Excel français).
    ValueError, avec le numéro de ligne, si la table est invalide.
    """
    texte = chemin.read_text(encoding='utf-8-sig')
    entete = texte.split('\n', 1)[0]
    lecteur = csv.DictReader(texte.splitlines(), delimiter=';' if ';' in entete else ',')
    if lecteur.fieldnames != COLONNES:
        raise ValueError(f'{chemin.name} : colonnes attendues : {", ".join(COLONNES)}')
    table, vues = [], set()
    for ligne in lecteur:
        try:
            brut, net = nombre(ligne['poids_brut_g'] or ''), nombre(ligne['poids_net_g'] or '')
            if net > brut:
                raise ValueError('le poids net dépasse le poids brut')
            if not (ligne['source'] or '').strip():
                raise ValueError('source vide')
            if ligne['statut'] not in STATUTS:
                raise ValueError(f'statut inconnu : {ligne["statut"]}')
            for expression in ligne['expressions'].split('|'):
                expression = norm(expression)
                if not expression:
                    raise ValueError('expression vide')
                if expression in vues:
                    raise ValueError(f'expression en double : {expression}')
                vues.add(expression)
                table.append(Poids(motif(expression), len(expression), brut, net,
                                   ligne['piece'].strip() == 'entier',
                                   ligne['ingredient'].strip() == '*'))
        except ValueError as erreur:
            raise ValueError(f'{chemin.name}, ligne {lecteur.line_num} : {erreur}') from None
    return sorted(table, key=lambda p: -p.longueur)


def poids_des_ingredients(ingredients: list) -> list:
    """Les poids par pièce de data/ingredients.csv, sous la même forme que la table."""
    return [Poids(motif(e), len(norm(e)), i.brut, i.net,
                  re.fullmatch(ANIMAUX, norm(i.nom)) is not None or i.brut == i.net, False)
            for i in ingredients if i.reference != CENT_GRAMMES for e in i.expressions]


# Unités physiques : grammes par unité (masse volumique de 1 pour les liquides).
PHYSIQUES = [(r'kg|kilos?', 1000), (r'mg', 0.001), (r'g|gr|grammes?', 1),
             (r'l|litres?', 1000), (r'dl', 100), (r'cl', 10), (r'ml', 1)]
# « 1 filet d'huile », mais pas « 1 filet d'agneau ».
FILET = (r'filets? (?=d (?!agneau)|de (jus|vinaigre|citron|creme|miel|sauce|cognac))', 5)
# Un morceau absent de la table ne prend pas le poids de l'animal entier.
MORCEAUX = (r'(hauts? de cuisses?|cuisses?|pilons?|ailes?|manchons?|rables?|foies?|coeurs?|gesiers?|'
            r'gigots?|epaules?|cotelettes?|cotes?|jarrets?|souris|joues?|langues?|queues?|rognons?|'
            r'pieds?|oreilles?|carres?|travers|rotis?|paves?|filets?)\b')
ANIMAUX = (r'\b(poulets?|poules?|coqs?|coquelets?|chapons?|volailles?|dindes?|canards?|canettes?|oies?|'
           r'pintades?|cailles?|pigeons?|pigeonneaux?|lapins?|agneaux?|moutons?|porcs?|cochons?|'
           r'veaux?|boeufs?|sangliers?|chevreuils?|biches?)\b')
# « graisse d'oie », « épices pour poulet » : pas une viande.
SANS_VIANDE = r'\b(graisses?|saindoux|epices?|sauces?|gelees?)\b'
SANS_OS = r'\bdesoss\w*|\bsans (l )?os\b'

NOMBRE = re.compile(r'^(\d+(?:[.,]\d+)?)(?:\s*/\s*(\d+))?\s*')
ADJECTIF = re.compile(r'^((petite?s?|grande?s?|grosses?|gros|jolie?s?|moyen(ne)?s?|belles?|beaux|bel|beau|'
                      r'bonnes?|bons?) )+')
# « 700 g », « 1,8 a 2 kg ».
ECRIT = re.compile(r'(\d+(?:[.,]\d+)?)(?:\s*(?:a|et|-)\s*(\d+(?:[.,]\d+)?))?\s*(kg|kilos?|g|gr|grammes?)\b')
PAR_PIECE = re.compile(r'^[^,;]*\b(chacune?|chaque|pieces?|l unite|l une?)\b')
AU_TOTAL = re.compile(r'\b(au total|en tout)\b')
# « de 200 g » après le nom : le poids d'une pièce.
DE = re.compile(r'\b(de|d)( environ)?$')
# « avec 50 g de beurre », « pour 500 g de viande » : le poids d'autre chose.
AUTRE = re.compile(r'\b(avec|pour|ou|plus|et|sinon|a defaut|(farci|garni|accompagne)e?s? (de|d))( environ)?$')
ALTERNATIVE = re.compile(r'^(ou|sinon|a defaut)\b')
# « pilon de dinde » n'est pas le « pilon » (de poulet) de la table.
AUTRE_ANIMAL = re.compile(rf'^ (de |d )(\w+ )?{ANIMAUX}')
# Au-delà, un nombre sans unité est une masse dont le « g » a été oublié.
NOMBRE_MAX = 100

MOTS = {'un': 1, 'une': 1, 'deux': 2, 'trois': 3, 'quatre': 4, 'cinq': 5, 'six': 6, 'sept': 7,
        'huit': 8, 'neuf': 9, 'dix': 10, 'onze': 11, 'douze': 12, 'quinze': 15, 'vingt': 20}
GROUPES = {'demi-douzaine': 6, 'demi douzaine': 6, 'dizaine': 10, 'douzaine': 12, 'quinzaine': 15,
           'vingtaine': 20}
_JETON = r'(?:\d+ \d/\d|\d+(?:[.,]\d+)?(?:/\d+)?|' + '|'.join(MOTS) + ')'
_GROUPE = re.compile(r'^(?:une )?(' + '|'.join(GROUPES) + r') (?:de |d )?')
_INTERVALLE = re.compile(rf'^({_JETON})\s*(?:a|ou|-)\s*({_JETON})(?= |$|(?:kg|g|cl|ml|l)\b)')
_SEUL = re.compile(r'^(\d+ \d/\d|' + '|'.join(MOTS) + r') (?!epices)')


def _valeur(jeton: str) -> float:
    """« 3 » -> 3, « trois » -> 3, « 1/2 » -> 0.5, « 1 1/2 » -> 1.5."""
    if jeton in MOTS:
        return MOTS[jeton]
    total = 0.0
    for partie in jeton.replace(',', '.').split(' '):
        haut, _, bas = partie.partition('/')
        total += float(haut) / (float(bas) or 1) if bas else float(haut)
    return total


def quantite_simple(texte: str) -> str:
    """Écrit en chiffres la quantité en tête : « deux cuisses » -> « 2 cuisses ».

    Un intervalle donne sa moyenne : « 3 ou 4 cuisses » -> « 3.5 cuisses ».
    """
    t = re.sub(r'\s+', ' ', re.sub('([½¼¾])', lambda m: {'½': ' 1/2', '¼': ' 1/4', '¾': ' 3/4'}[m[1]],
                                   texte)).strip()

    def avec(nombre: float, reste: str) -> str:
        return f'{nombre:.4f}'.rstrip('0').rstrip('.') + ' ' + reste.strip()

    m = _GROUPE.match(t)
    if m:
        return avec(GROUPES[m[1]], t[m.end():])
    t = re.sub(r'^((?:un |une |\d+ )?)demi-', r'\1demi ', t)
    m = _INTERVALLE.match(t)
    if m and _valeur(m[1]) < _valeur(m[2]):
        return avec((_valeur(m[1]) + _valeur(m[2])) / 2, t[m.end():])
    m = _SEUL.match(t)
    # « un demi poulet » est lu plus loin ; « 1 4/4 » est une taille de boîte.
    if m and not t[m.end():].startswith('demi') and not re.search(r'(\d)/\1', m[1]):
        return avec(_valeur(m[1]), t[m.end():])
    return t


def _quantite(texte: str):
    """(nombre ou None, reste) : « 1/2 poulet » -> (0.5, « poulet »)."""
    n, t = None, texte
    m = NOMBRE.match(t)
    if m:
        n = float(m.group(1).replace(',', '.'))
        if m.group(2):
            n /= float(m.group(2)) or 1
        t = t[m.end():]
    elif re.match(r'(un|une) ', t):
        n, t = 1.0, t.split(' ', 1)[1]
    elif re.match(r'(demi|une demie?) ', t):
        n, t = 0.5, t.split(' ', 1)[1]
    if t.startswith('demi ') or t.startswith('demie '):
        n, t = (n or 1) * 0.5, t.split(' ', 1)[1]
    return n, t


def _entree(reste: str, regle: str, table: list):
    """Entrée de la table au début du reste, ou None."""
    for texte in (reste, ADJECTIF.sub('', reste)):
        for p in table:
            m = re.match(p.motif, texte)
            # « 5 noix » : le fruit, pas la mesure (« 1 noix de beurre »).
            if m and p.mesure and m.group() == regle:
                continue
            # « tomates cerises » n'est pas une « tomate » : la règle en sait plus.
            if m and (p.mesure or (m.end() >= len(regle) and not AUTRE_ANIMAL.match(texte[m.end():]))):
                return p
    return None


def _apres(texte: str, principale: str):
    """(suite, parenthèse) de la ligne après sa partie principale, sans les alternatives."""
    suite = texte[len(principale):].strip()
    if not suite.startswith('('):
        return '', ''
    parenthese, _, suite = suite[1:].partition(')')
    parenthese = parenthese.strip()
    return (re.split(r'\(| ou ', suite, maxsplit=1)[0].strip(),
            '' if ALTERNATIVE.match(parenthese) else parenthese)


def _poids_ecrit(dehors: str, parenthese: str, n: float, attendu: float):
    """Masse écrite après la quantité (« d'environ 700 g », « (1 kg) »), ou None.

    attendu : poids habituel d'une pièce, 0 si inconnu.
    """
    for texte in (dehors, parenthese):
        for m in ECRIT.finditer(texte):
            avant, apres = texte[:m.start()].rstrip(), texte[m.end():]
            if AUTRE.search(avant) or (texte is parenthese and re.match(r' (de|d) ', apres)):
                continue
            valeur = float(m.group(1).replace(',', '.'))
            if m.group(2):
                valeur = (valeur + float(m.group(2).replace(',', '.'))) / 2
            if m.group(3).startswith('k'):
                valeur *= 1000
            if valeur <= 0:
                continue
            if AU_TOTAL.search(texte):
                return valeur
            if PAR_PIECE.match(apres) or (texte is dehors and DE.search(avant)):
                return valeur * n
            # « 6 cuisses, environ 1 kg » : total ou pièce, selon le plus vraisemblable.
            if attendu and n > 0:
                ecart = lambda g: abs(math.log(g / (n * attendu)))
                return min(valeur, valeur * n, key=ecart)
            return valeur
    return None


def peser(texte: str, regle: str, piece: float, defaut: float, vrac: float, table: list):
    """(poids brut, poids net) en grammes d'une ligne normalisée, ou None si inconnu.

    texte : passé par quantite_simple ; regle : texte reconnu par la règle du produit ;
    piece : son poids par pièce (0 sans).
    """
    principale = principal(texte)
    n, reste = _quantite(principale)
    suite, parenthese = _apres(texte, principale)
    dehors = f'{reste} {suite}'.strip()
    sans_os = re.search(SANS_OS, f'{dehors} {parenthese}')

    def ecrite(brut, p):
        """Poids écrit dans la ligne : avec les os, sauf « désossé »."""
        return brut, brut if p is None or sans_os else brut * p.net / p.brut

    simple = ADJECTIF.sub('', reste)
    for motif, grammes in PHYSIQUES:
        m = re.match(rf'({motif})\b\s*(de |d )?', simple)
        if m:
            # « 1 kg de cuisses » a des os ; « 1 kg de poulet », on ne sait pas.
            p = _entree(simple[m.end():], regle, [p for p in table if not (p.entier or p.mesure)])
            return ecrite((1 if n is None else n) * grammes, p)
    if n is not None and n >= NOMBRE_MAX:
        return n, n
    combien = 1 if n is None else n
    p = _entree(reste, regle, table)
    ecrit = _poids_ecrit(dehors, parenthese, combien, p.brut if p else piece)
    if ecrit is not None:
        return ecrite(ecrit, p)
    # « poulet » sans quantité : sûrement pas l'animal entier.
    if p and not (n is None and p.entier and p.net < p.brut):
        return combien * p.brut, combien * p.net
    if re.match(FILET[0], simple):
        return combien * FILET[1], combien * FILET[1]
    morceau = re.match(MORCEAUX, simple)
    if morceau and re.search(ANIMAUX, simple):
        # Le poids de la règle ne vaut que pour ce morceau de cet animal.
        if not piece or morceau.group(1).rstrip('s') not in regle or not re.search(ANIMAUX, regle):
            return None
    masse = combien * (piece or (vrac if n is None else defaut))
    return masse, masse
