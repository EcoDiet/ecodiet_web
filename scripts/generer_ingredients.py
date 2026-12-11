"""Recopie data/ingredients.csv et data/poids_ingredients.csv dans l'app.

À lancer après chaque modification de ces fichiers. Dans l'ordre :
  1. assets/data/carbone.json (scripts/carbone_mapping.py) ;
  2. assets/data/nutrition.json (scripts/nutrition_mapping.py) ;
  3. les macros et le CO2 de chaque ingrédient, dans data/ingredients.csv et
     assets/data/ingredients.json.

Usage : python3 scripts/generer_ingredients.py
"""

import csv
import json

import carbone_mapping
import nutrition_mapping
from ingredients import CALCULEES, COLONNES, FICHIER, lire_ingredients, motif

SORTIE = carbone_mapping.ROOT / 'assets' / 'data' / 'ingredients.json'


def valeurs(ingredient, carbone: dict, nutrition: dict) -> list:
    """Les colonnes CALCULEES : macros sur le poids sans os, CO2 sur le poids avec os."""
    cle = carbone_mapping.cle_produit(ingredient)
    aliment = nutrition[cle]
    macros = [aliment[c] * ingredient.net / 100 for c in ('kcal', 'proteines', 'glucides', 'lipides', 'fibres')]
    return [float(f'{v:.4g}') for v in [*macros, carbone[cle]['co2'] * ingredient.brut / 1000]]


def main() -> None:
    carbone_mapping.main()
    nutrition_mapping.construire()
    carbone, nutrition = (json.loads(f.read_text(encoding='utf-8'))['produits']
                          for f in (nutrition_mapping.CARBONE, nutrition_mapping.SORTIE))
    ingredients = lire_ingredients()
    calculs = [valeurs(i, carbone, nutrition) for i in ingredients]

    SORTIE.write_text(json.dumps({'ingredients': [{
        'nom': i.nom, 'motifs': [motif(e) for e in i.expressions], 'reference': i.reference,
        'poids': i.net, 'poids_avec_os': i.brut,
        **dict(zip(('kcal', 'proteines', 'glucides', 'lipides', 'fibres', 'co2'), calcul)),
        'dessert': i.dessert, 'repas': i.repas, 'petit_dejeuner': i.petit_dejeuner,
    } for i, calcul in zip(ingredients, calculs)]}, ensure_ascii=False, separators=(',', ':')) + '\n',
        encoding='utf-8')

    texte = FICHIER.read_text(encoding='utf-8-sig')
    lignes = list(csv.DictReader(texte.splitlines(), delimiter=';' if ';' in texte.split('\n', 1)[0] else ','))
    with open(FICHIER, 'w', encoding='utf-8-sig', newline='') as f:
        sortie = csv.DictWriter(f, COLONNES, delimiter=';', lineterminator='\n')
        sortie.writeheader()
        for ligne, calcul in zip(lignes, calculs):
            ligne.update(zip(CALCULEES, (f'{v:g}'.replace('.', ',') for v in calcul)))
            sortie.writerow(ligne)
    print(f'{len(ingredients)} ingrédients écrits dans {SORTIE.relative_to(carbone_mapping.ROOT)}')


if __name__ == '__main__':
    main()
