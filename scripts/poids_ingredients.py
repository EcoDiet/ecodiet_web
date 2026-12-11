"""Poids des ingrédients qui ne sont pas en grammes, d'après data/poids_ingredients.csv.

« 4 cuisses de lapin » : la table donne 225 g par cuisse avec os (poids brut, pour le
carbone) et 195 g sans os (poids net, pour les macros).

Le CSV s'ouvre dans un tableur. Après une modification, lancer
`python3 scripts/carbone_mapping.py`, qui le vérifie et le recopie dans
assets/data/carbone.json. L'app refait le même choix de poids dans
lib/services/ingredient_weight.dart : toute modification de la logique doit y être
reportée (test/fixtures/poids_cas.json vérifie les deux).
"""

import csv
import re
from collections import namedtuple
from pathlib import Path

from texte_ingredient import norm, principal

TABLE = Path(__file__).resolve().parent.parent / 'data' / 'poids_ingredients.csv'
COLONNES = ['ingredient', 'piece', 'expressions', 'poids_brut_g', 'poids_net_g', 'source', 'statut']
STATUTS = {'source', 'estime', 'a_verifier'}

# motif : regex sur le texte normalisé, sans ancre. entier : la pièce entière, pas un
# morceau. mesure : valeur générale d'une mesure de cuisine (ingrédient « * »).
Poids = namedtuple('Poids', 'motif longueur brut net entier mesure')


def _motif(expression: str) -> str:
    """« cuisse de lapin » -> motif qui accepte aussi « cuisses de lapins »."""
    mots = [re.escape(m) + ('[sx]?' if len(m) >= 3 else '') for m in expression.split()]
    return ' '.join(mots) + r'\b'


def _nombre(texte: str) -> float:
    valeur = float(texte.strip().replace(',', '.'))
    if not 0 < valeur < 100000:
        raise ValueError(f'poids hors limites : {texte}')
    return valeur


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
            brut, net = _nombre(ligne['poids_brut_g'] or ''), _nombre(ligne['poids_net_g'] or '')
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
                table.append(Poids(_motif(expression), len(expression), brut, net,
                                   ligne['piece'].strip() == 'entier',
                                   ligne['ingredient'].strip() == '*'))
        except ValueError as erreur:
            raise ValueError(f'{chemin.name}, ligne {lecteur.line_num} : {erreur}') from None
    return sorted(table, key=lambda p: -p.longueur)


# Unités physiques : grammes par unité (masse volumique de 1 pour les liquides).
PHYSIQUES = [(r'kg|kilos?', 1000), (r'mg', 0.001), (r'g|gr|grammes?', 1),
             (r'l|litres?', 1000), (r'dl', 100), (r'cl', 10), (r'ml', 1)]
# « 1 filet d'huile », mais pas « 1 filet d'agneau ».
FILET = (r'filets? (?=d (?!agneau)|de (jus|vinaigre|citron|creme|miel|sauce|cognac))', 5)
# Un morceau absent de la table ne prend pas le poids de l'animal entier.
MORCEAUX = (r'(hauts? de cuisses?|cuisses?|pilons?|ailes?|manchons?|rables?|foies?|coeurs?|gesiers?|'
            r'gigots?|epaules?|cotelettes?|cotes?|jarrets?|souris|joues?|langues?|queues?|rognons?|'
            r'pieds?|oreilles?|carres?|travers|rotis?|paves?|filets?)\b')
ANIMAUX = (r'\b(poulets?|dindes?|canards?|canettes?|oies?|pintades?|cailles?|lapins?|agneaux?|'
           r'moutons?|porcs?|veaux?|boeufs?|sangliers?|chevreuils?|biches?)\b')
SANS_OS = r'\bdesoss\w*|\bsans (l )?os\b'

NOMBRE = re.compile(r'^(\d+(?:[.,]\d+)?)(?:\s*/\s*(\d+))?\s*')
ADJECTIF = re.compile(r'^(petite?s?|grosse?s?|belles?|bonnes?|bon|beau|gros) ')
# « 700 g », « 1,8 a 2 kg ».
ECRIT = re.compile(r'(\d+(?:[.,]\d+)?)(?:\s*(?:a|et|-)\s*(\d+(?:[.,]\d+)?))?\s*(kg|kilos?|g|gr|grammes?)\b')
PAR_PIECE = re.compile(r'\s*(chacune?|l une?|(la |par )?piece)\b')
# Au-delà, un nombre sans unité est une masse dont le « g » a été oublié.
NOMBRE_MAX = 100


def _quantite(texte: str):
    """(nombre ou None, reste) : « 1/2 poulet » -> (0.5, « poulet »)."""
    n, t = None, texte
    m = NOMBRE.match(t)
    if m:
        n = float(m.group(1).replace(',', '.'))
        if m.group(2):
            n /= float(m.group(2))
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
            # « tomates cerises » n'est pas une « tomate » : la règle en sait plus.
            if m and (p.mesure or m.end() >= len(regle)):
                return p
    return None


def _poids_ecrit(reste: str, suite: str, n: float):
    """Masse écrite après la quantité (« d'environ 700 g », « (1 kg) »), ou None."""
    parenthese = ''
    if suite.startswith('('):
        parenthese = suite[1:].split(')', 1)[0].strip()
        if parenthese.startswith('ou '):
            parenthese = ''
    for texte, dedans in ((reste, False), (parenthese, True)):
        m = ECRIT.search(texte)
        if not m:
            continue
        valeur = float(m.group(1).replace(',', '.'))
        if m.group(2):
            valeur = (valeur + float(m.group(2).replace(',', '.'))) / 2
        if m.group(3).startswith('k'):
            valeur *= 1000
        par_piece = not dedans or PAR_PIECE.match(texte[m.end():])
        return valeur * (n if par_piece else 1)
    return None


def peser(texte: str, regle: str, piece: float, defaut: float, vrac: float, table: list):
    """(poids brut, poids net) en grammes d'une ligne normalisée, ou None si inconnu.

    regle : texte reconnu par la règle du produit ; piece : son poids par pièce (0 sans).
    """
    principale = principal(texte)
    n, reste = _quantite(principale)
    sans_os = re.search(SANS_OS, texte)

    def paire(brut, p):
        net = brut if p is None or sans_os else brut * p.net / p.brut
        return brut, net

    simple = ADJECTIF.sub('', reste)
    for motif, grammes in PHYSIQUES:
        m = re.match(rf'({motif})\b\s*(de |d )?', simple)
        if m:
            # « 1 kg de cuisses » a des os ; « 1 kg de poulet », on ne sait pas.
            p = _entree(simple[m.end():], regle, [p for p in table if not (p.entier or p.mesure)])
            return paire((1 if n is None else n) * grammes, p)
    if n is not None and n >= NOMBRE_MAX:
        return n, n
    combien = 1 if n is None else n
    p = _entree(reste, regle, table)
    ecrit = _poids_ecrit(reste, texte[len(principale):].strip(), combien)
    if ecrit is not None:
        return paire(ecrit, p)
    if p:
        return paire(combien * p.brut, p)
    if re.match(FILET[0], simple):
        return paire(combien * FILET[1], None)
    morceau = re.match(MORCEAUX, simple)
    if morceau and morceau.group(1).rstrip('s') not in regle and re.search(ANIMAUX, simple):
        return None
    return paire(combien * (piece or (vrac if n is None else defaut)), None)
