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

from texte_ingredient import norm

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
