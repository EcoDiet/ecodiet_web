"""Ingrédients de l'app : data/ingredients.csv, une ligne par ingrédient.

Se modifie à la main (il s'ouvre dans Excel) : nom, poids sans et avec os, catégories
(dessert, repas, petit-déjeuner), autres textes reconnus, codes Agribalyse et Ciqual.
Les colonnes de CALCULEES (macros et CO2 pour la quantité de « reference ») sont
réécrites par scripts/generer_ingredients.py : les changer à la main ne sert à rien.

reference : « 100 g » pour un ingrédient sans poids par pièce ; sinon (« 1 pièce »,
« 1 tranche ») le poids sert aux lignes sans grammes (« 4 cuisses de lapin »).
"""

import csv
import re
from collections import namedtuple
from pathlib import Path

from texte_ingredient import norm

FICHIER = Path(__file__).resolve().parent.parent / 'data' / 'ingredients.csv'
CALCULEES = ['kcal', 'proteines_g', 'glucides_g', 'lipides_g', 'fibres_g', 'co2_kg']
COLONNES = ['nom_ingredient', 'reference', 'poids_g', 'poids_avec_os_g', *CALCULEES,
            'is_dessert', 'is_meal', 'is_breakfast', 'expressions',
            'code_agribalyse', 'code_ciqual', 'valeurs_empruntees_a', 'source_poids', 'statut']
STATUTS = {'source', 'estime', 'valide', 'reference'}
CENT_GRAMMES = '100 g'
BOOLEENS = {'true': True, 'vrai': True, 'false': False, 'faux': False}

Ingredient = namedtuple('Ingredient', 'nom reference net brut dessert repas petit_dejeuner '
                                      'expressions agribalyse ciqual')


def motif(expression: str) -> str:
    """« cuisse de lapin » -> motif qui accepte aussi « cuisses de lapins »."""
    mots = [re.escape(m) + ('[sx]?' if len(m) >= 3 else '') for m in norm(expression).split()]
    return ' '.join(mots) + r'\b'


def nombre(texte: str) -> float:
    """Poids en grammes, strictement positif, avec un point ou une virgule décimale."""
    valeur = float(texte.strip().replace(',', '.'))
    if not 0 < valeur < float('inf'):
        raise ValueError(f'poids invalide : {texte}')
    return valeur


def _booleen(texte: str) -> bool:
    try:
        return BOOLEENS[texte.strip().lower()]
    except KeyError:
        raise ValueError(f'true ou false attendu : {texte}') from None


def _ingredient(ligne: dict, vues: set) -> Ingredient:
    ligne = {c: (ligne[c] or '').strip() for c in COLONNES}
    for colonne in ('nom_ingredient', 'reference', 'code_agribalyse', 'code_ciqual', 'source_poids'):
        if not ligne[colonne]:
            raise ValueError(f'{colonne} vide')
    net, brut = nombre(ligne['poids_g']), nombre(ligne['poids_avec_os_g'])
    if net > brut:
        raise ValueError('le poids sans os dépasse le poids avec os')
    if ligne['statut'] not in STATUTS:
        raise ValueError(f'statut inconnu : {ligne["statut"]}')
    categories = [_booleen(ligne[c]) for c in ('is_dessert', 'is_meal', 'is_breakfast')]
    if not any(categories):
        raise ValueError('aucune catégorie')
    expressions = [e.strip() for e in [ligne['nom_ingredient'], *ligne['expressions'].split('|')] if e.strip()]
    for expression in expressions:
        if norm(expression) in vues:
            raise ValueError(f'expression en double : {expression}')
        vues.add(norm(expression))
    return Ingredient(ligne['nom_ingredient'], ligne['reference'], net, brut, *categories,
                      expressions, ligne['code_agribalyse'], ligne['code_ciqual'])


def lire_ingredients(chemin: Path = FICHIER) -> list:
    """Les ingrédients du fichier. ValueError, avec le numéro de ligne, s'il est invalide."""
    texte = chemin.read_text(encoding='utf-8-sig')
    lecteur = csv.DictReader(texte.splitlines(), delimiter=';' if ';' in texte.split('\n', 1)[0] else ',')
    if lecteur.fieldnames != COLONNES:
        raise ValueError(f'{chemin.name} : colonnes attendues : {", ".join(COLONNES)}')
    ingredients, vues = [], set()
    for ligne in lecteur:
        try:
            ingredients.append(_ingredient(ligne, vues))
        except ValueError as erreur:
            raise ValueError(f'{chemin.name}, ligne {lecteur.line_num} : {erreur}') from None
    return ingredients
