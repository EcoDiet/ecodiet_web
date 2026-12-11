"""Tests de data/ingredients.csv et de scripts/ingredients.py.

Usage : python3 -m unittest discover -s scripts -p 'test_*.py'
"""

import tempfile
import unittest
from pathlib import Path

import carbone_mapping
from ingredients import COLONNES, lire_ingredients

LAPIN = {
    'nom_ingredient': 'cuisse de lapin', 'reference': '1 pièce', 'poids_g': '195', 'poids_avec_os_g': '225',
    'is_dessert': 'false', 'is_meal': 'true', 'is_breakfast': 'false',
    'code_agribalyse': '34001', 'code_ciqual': '34001', 'source_poids': 'fiche', 'statut': 'source',
}


def table_de(*lignes):
    with tempfile.TemporaryDirectory() as dossier:
        chemin = Path(dossier) / 'ingredients.csv'
        chemin.write_text('\n'.join([';'.join(COLONNES)] + [
            ';'.join(ligne.get(c, '') for c in COLONNES) for ligne in lignes]) + '\n', encoding='utf-8-sig')
        return lire_ingredients(chemin)


class LireIngredients(unittest.TestCase):
    def test_ligne(self):
        lapin, = table_de({**LAPIN, 'expressions': 'patte de lapin', 'poids_avec_os_g': '225,5'})
        self.assertEqual((lapin.brut, lapin.net), (225.5, 195))
        self.assertEqual(lapin.expressions, ['cuisse de lapin', 'patte de lapin'])
        self.assertEqual((lapin.dessert, lapin.repas, lapin.petit_dejeuner), (False, True, False))

    def test_excel_ecrit_vrai_et_faux(self):
        # Excel français réécrit true / false en VRAI / FAUX à l'enregistrement.
        lapin, = table_de({**LAPIN, 'is_meal': 'VRAI', 'is_dessert': 'FAUX'})
        self.assertEqual((lapin.dessert, lapin.repas), (False, True))

    def test_refus(self):
        cas = {
            'net > brut': {'poids_g': '300'},
            'poids vide': {'poids_g': ''},
            'catégorie illisible': {'is_meal': 'peut-être'},
            'aucune catégorie': {'is_meal': 'false'},
            'statut inconnu': {'statut': 'ok'},
            'code vide': {'code_ciqual': ''},
        }
        for nom, change in cas.items():
            with self.subTest(nom), self.assertRaisesRegex(ValueError, 'ligne 2'):
                table_de({**LAPIN, **change})
        with self.assertRaisesRegex(ValueError, 'ligne 3.*double'):
            table_de(LAPIN, LAPIN)


class VraiFichier(unittest.TestCase):
    def test_chaque_ingredient_donne_son_produit_et_son_poids(self):
        for i in lire_ingredients():
            piece = i.reference != '100 g'
            for expression in i.expressions:
                with self.subTest(expression):
                    code, brut, net = carbone_mapping.analyser(
                        f'1 {expression}' if piece else f'100 g de {expression}')
                    self.assertEqual(code, carbone_mapping.cle_produit(i))
                    if piece:
                        self.assertAlmostEqual(brut, i.brut)
                        self.assertAlmostEqual(net, i.net)

    def test_lignes_proches_d_un_ingredient(self):
        # Un nom contenu dans un autre ne doit pas lui prendre son produit.
        for ligne, code in {
            '4 tranches de jambon cru': '28811',
            '4 tranches de jambon de Parme': '28811',
            '1 kg de fraise de veau': '6560',
            "1 cuillère à soupe de graisse d'oie": '16560',
            '50 g de graisse de canard': '16550',
            '2 pâtes feuilletées': '23421',
            '8 feuilles de laitues': '25604',
            '2 boudins noirs': '8703',
            '4 tranches de pains de mie': '7200',
        }.items():
            with self.subTest(ligne):
                self.assertEqual(carbone_mapping.analyser(ligne)[0], code)


if __name__ == '__main__':
    unittest.main()
