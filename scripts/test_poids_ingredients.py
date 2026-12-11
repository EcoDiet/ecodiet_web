"""Tests de scripts/poids_ingredients.py.

Usage : python3 -m unittest discover -s scripts -p 'test_poids_ingredients.py'
"""

import csv
import json
import re
import tempfile
import unittest
from pathlib import Path

import carbone_mapping
from poids_ingredients import TABLE, lire_table

ENTETE = 'ingredient;piece;expressions;poids_brut_g;poids_net_g;source;statut'
LAPIN = 'lapin;cuisse;cuisse de lapin;225;195;fiche;source'


def table_de(*lignes, entete=ENTETE, encodage='utf-8'):
    with tempfile.TemporaryDirectory() as dossier:
        chemin = Path(dossier) / 'poids.csv'
        chemin.write_text('\n'.join([entete, *lignes]) + '\n', encoding=encodage)
        return lire_table(chemin)


class LireTable(unittest.TestCase):
    def test_pluriels_et_accents(self):
        poids, = table_de(LAPIN)
        self.assertTrue(re.fullmatch(poids.motif, 'cuisses de lapins'))
        self.assertEqual((poids.brut, poids.net), (225, 195))
        self.assertFalse(poids.entier)
        self.assertFalse(poids.mesure)

    def test_oeuf(self):
        poids, = table_de("œuf;jaune;jaune d'œuf;17;17;fiche;estime")
        self.assertTrue(re.fullmatch(poids.motif, 'jaunes d oeufs'))

    def test_expressions_multiples_et_mesure(self):
        table = table_de('*;cuillère à café;cuillère à café|cac;5;5;app;estime')
        self.assertEqual(len(table), 2)
        self.assertTrue(all(p.mesure for p in table))

    def test_plus_longue_expression_en_premier(self):
        table = table_de('oignon;entier;oignon;100;100;app;estime',
                         'oignon;grelot;oignon grelot;15;15;app;estime')
        self.assertEqual([p.brut for p in table], [15, 100])
        self.assertTrue(table[1].entier)

    def test_fichier_enregistre_par_excel(self):
        # Excel français : BOM, « ; » et virgule décimale. Ailleurs : « , ».
        poids, = table_de('canard;cuisse;cuisse de canard;325;227,5;fiche;source',
                          encodage='utf-8-sig')
        self.assertEqual(poids.net, 227.5)
        poids, = table_de(LAPIN.replace(';', ','), entete=ENTETE.replace(';', ','))
        self.assertEqual(poids.net, 195)

    def test_refus(self):
        cas = {
            'net > brut': ['lapin;cuisse;cuisse de lapin;225;300;fiche;source'],
            'poids vide': ['lapin;cuisse;cuisse de lapin;;195;fiche;source'],
            'poids nul': ['lapin;cuisse;cuisse de lapin;0;0;fiche;source'],
            'poids illisible': ['lapin;cuisse;cuisse de lapin;env. 200;195;fiche;source'],
            'source vide': ['lapin;cuisse;cuisse de lapin;225;195;;source'],
            'statut inconnu': ['lapin;cuisse;cuisse de lapin;225;195;fiche;ok'],
            'expression vide': ['lapin;cuisse;;225;195;fiche;source'],
            'expression en double': [LAPIN, LAPIN],
        }
        for nom, lignes in cas.items():
            with self.subTest(nom), self.assertRaisesRegex(ValueError, f'ligne {len(lignes) + 1}'):
                table_de(*lignes)

    def test_colonnes_manquantes(self):
        with self.assertRaisesRegex(ValueError, 'colonnes'):
            table_de('lapin;225', entete='ingredient;poids')

    def test_vraie_table(self):
        # data/poids_ingredients.csv et data/ingredients.csv réunis.
        cuisse = next(p for p in carbone_mapping.POIDS if re.fullmatch(p.motif, 'cuisses de lapin'))
        self.assertEqual((cuisse.brut, cuisse.net), (225, 195))


class ChoisirLePoids(unittest.TestCase):
    def test_cas_communs(self):
        # Les mêmes cas que l'app (test/ingredient_weight_test.dart).
        cas = json.loads((carbone_mapping.ROOT / 'test' / 'fixtures' / 'poids_cas.json')
                         .read_text(encoding='utf-8'))
        for ligne, brut, net in cas:
            with self.subTest(ligne):
                resultat = carbone_mapping.analyser(ligne)
                if brut is None:
                    self.assertEqual(resultat, 'poids_inconnu')
                else:
                    self.assertAlmostEqual(resultat[1], brut, delta=0.01)
                    self.assertAlmostEqual(resultat[2], net, delta=0.01)

    def test_negligeable_et_inconnu(self):
        self.assertEqual(carbone_mapping.analyser('1 pincée de sel'), 0)
        self.assertIsNone(carbone_mapping.analyser('un ingrédient mystère'))

    def test_quantite_sur_une_ligne_negligeable(self):
        self.assertEqual(carbone_mapping.analyser('1 ou 2 pincées de sel'), 0)

    def test_toute_la_table_est_utilisable(self):
        # Une viande sans produit associé doit au moins masquer l'estimation.
        with open(TABLE, encoding='utf-8-sig') as f:
            for ligne in csv.DictReader(f, delimiter=';'):
                for expression in ligne['expressions'].split('|'):
                    if ligne['ingredient'] != '*':
                        with self.subTest(expression):
                            self.assertIsNotNone(carbone_mapping.analyser(f'1 {expression}'))


if __name__ == '__main__':
    unittest.main()
