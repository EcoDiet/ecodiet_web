"""Normalisation d'une ligne d'ingrédient, partagée par saison_mapping.py et carbone_mapping.py.

L'app applique les mêmes règles au chargement (lib/rules/ingredient_text.dart) : toute
modification ici doit y être reportée. Le test test/rules/ingredient_rules_parity_test.dart
compare les deux sur toute la base (BDD/attendu_*.json, écrits par les scripts).
"""

import re

# Table explicite (et non unicodedata) pour que Dart fasse exactement la même chose.
ACCENTS = {
    **dict.fromkeys('àáâãäå', 'a'), 'ç': 'c', **dict.fromkeys('èéêë', 'e'),
    **dict.fromkeys('ìíîï', 'i'), 'ñ': 'n', **dict.fromkeys('òóôõö', 'o'),
    **dict.fromkeys('ùúûü', 'u'), **dict.fromkeys('ýÿ', 'y'), 'œ': 'oe', 'æ': 'ae',
}

# Apostrophes perdues dans les données : « jaunes doeuf », « lhuile dolive ».
APOSTROPHE = re.compile(
    r'\b([dl])(oeufs?|agneau|huitres?|huile|olive|arachide|ail|eau|epices?|oignons?)\b')


def norm(nom: str) -> str:
    """Minuscules, sans accents ni guillemets, espaces simples."""
    s = ''.join(ACCENTS.get(c, c) for c in nom.lower())
    s = re.sub(r"[\"'’`\\]", ' ', s)
    s = APOSTROPHE.sub(r'\1 \2', s)
    return re.sub(r'\s+', ' ', s).strip()


def principal(texte: str) -> str:
    """Partie avant une alternative : « 2 tomates (ou 1 boîte) » -> « 2 tomates »."""
    return re.split(r'\(| ou ', texte, maxsplit=1)[0].strip() or texte
