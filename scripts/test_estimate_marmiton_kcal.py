"""Checks the assumptions users will see in provisional kcal estimates."""

import unittest

from estimate_marmiton_kcal import estimate_ingredient, estimate_recipe


CIQUAL = {
    "11000": {"kcal_100g": "109", "name": "Ail, cru"},
    "20087": {"kcal_100g": "33.6"},
    "11017": {"kcal_100g": "0"},
    "11015": {"kcal_100g": "331"},
    "17270": {"kcal_100g": "899"},
    "17001": {"kcal_100g": "899"},
    "16414": {"kcal_100g": "731"},
    "9100": {"kcal_100g": "350"},
    "9104": {"kcal_100g": "155"},
    "9436": {"kcal_100g": "350"},
    "19033": {"kcal_100g": "47.5"},
    "19016": {"kcal_100g": "63.9"},
    "18066": {"kcal_100g": "0"},
    "20009": {"kcal_100g": "30.2"},
    "20097": {"kcal_100g": "61.7"},
    "19410": {"kcal_100g": "285"},
    "5215": {"kcal_100g": "55.3"},
    "4023": {"kcal_100g": "76.4"},
    "11104": {"kcal_100g": "39.9"},
    "28501": {"kcal_100g": "269"},
    "36017": {"kcal_100g": "110"},
    "22002": {"kcal_100g": "307"},
    "9810": {"kcal_100g": "364"},
    "11070": {"kcal_100g": "107"},
    "20068": {"kcal_100g": "99.2"},
    "11013": {"kcal_100g": "151"},
    "28009": {"kcal_100g": "208", "name": "Porc, palette crue"},
    "20239": {"kcal_100g": "35.9", "name": "Oignon jaune, cru"},
    "20260": {"kcal_100g": "45.5", "name": "Tomate, coulis"},
    "20987": {"kcal_100g": "257", "name": "Nori, séchée"},
    "1001": {"kcal_100g": "233", "name": "Eau de vie de fruits"},
    "11223": {"kcal_100g": "50.7", "name": "Sauce d'huître"},
    "6270": {"kcal_100g": "144", "name": "Boeuf, paleron cru"},
    "28102": {"kcal_100g": "149", "name": "Porc, rouelle de jambon crue"},
}


class EstimateMarmitonKcalTest(unittest.TestCase):
    def test_one_red_pepper_uses_average_edible_weight(self):
        item = estimate_ingredient("1 poivron rouge", CIQUAL)
        self.assertEqual(item["masse_g"], 119)
        self.assertEqual(item["code_ciqual"], "20087")
        self.assertAlmostEqual(item["kcal"], 39.98)

    def test_salt_zero_and_pepper_small_assumed_amount(self):
        self.assertEqual(estimate_ingredient("sel", CIQUAL)["kcal"], 0)
        self.assertEqual(estimate_ingredient("poivre", CIQUAL)["masse_g"], 0.3)
        self.assertEqual(estimate_ingredient("sel et poivre", CIQUAL)["kcal"], 0.99)

    def test_oil_uses_explicit_or_labelled_default_quantities(self):
        self.assertEqual(estimate_ingredient("2 cuillères à soupe d'huile d'olive", CIQUAL)["masse_g"], 27)
        assumed = estimate_ingredient("huile d'olive", CIQUAL)
        self.assertEqual(assumed["masse_g"], 13.5)
        self.assertEqual(assumed["methode"], "huile_sans_quantite_1_cuillere_soupe_supposee")
        self.assertEqual(estimate_ingredient("huile", CIQUAL)["code_ciqual"], "17001")
        self.assertEqual(estimate_ingredient("4 cuillères d'huile d'olive", CIQUAL)["masse_g"], 54)
        self.assertEqual(estimate_ingredient("1 filet d'huile d'olive", CIQUAL)["masse_g"], 4.5)
        self.assertEqual(estimate_ingredient("2 huile d'olive", CIQUAL)["source_estimation"], "ciqual_famille_approx")

    def test_explicit_grams_still_need_a_food_match(self):
        item = estimate_ingredient("50 g de beurre", CIQUAL)
        self.assertEqual(item["code_ciqual"], "16414")
        self.assertEqual(item["kcal"], 365.5)

    def test_flour_spoon_and_missing_amount_are_explicit_assumptions(self):
        spoon = estimate_ingredient("2 cuillères à soupe de farine", CIQUAL)
        self.assertEqual(spoon["masse_g"], 16)
        self.assertEqual(spoon["kcal"], 56)
        self.assertEqual(estimate_ingredient("2 cuillères de farine", CIQUAL)["masse_g"], 16)
        missing = estimate_ingredient("farine", CIQUAL)
        self.assertEqual(missing["masse_g"], 20)
        self.assertIn("supposes", missing["methode"])
        self.assertEqual(missing["hypothese_aliment"], "farine_ble_T55_par_defaut")
        self.assertEqual(estimate_ingredient("100 g de farine de maïs", CIQUAL)["source_estimation"], "unknown")

    def test_milk_volume_and_food_variant(self):
        milk = estimate_ingredient("25 cl de lait", CIQUAL)
        self.assertEqual(milk["masse_g"], 257.5)
        self.assertEqual(milk["code_ciqual"], "19033")
        self.assertEqual(milk["hypothese_aliment"], "lait_demi_ecreme_par_defaut")
        self.assertEqual(estimate_ingredient("10 cl de lait entier", CIQUAL)["code_ciqual"], "19016")
        self.assertEqual(estimate_ingredient("lait", CIQUAL)["masse_g"], 257.5)

    def test_water_needs_no_quantity_for_zero_kcal(self):
        self.assertEqual(estimate_ingredient("eau", CIQUAL)["kcal"], 0)
        self.assertEqual(estimate_ingredient("50 cl d'eau", CIQUAL)["masse_g"], 500)
        self.assertEqual(estimate_ingredient("12.5 cl d'eau", CIQUAL)["masse_g"], 125)
        self.assertEqual(estimate_ingredient("0,5 l de lait", CIQUAL)["masse_g"], 515)

    def test_carrot_and_shallot_count_use_portion_weights(self):
        self.assertEqual(estimate_ingredient("2 carottes", CIQUAL)["masse_g"], 122)
        self.assertEqual(estimate_ingredient("1 échalote", CIQUAL)["masse_g"], 25)
        self.assertEqual(estimate_ingredient("20 cl de crème fraîche", CIQUAL)["masse_g"], 200)
        self.assertEqual(estimate_ingredient("1 pot de crème fraîche (20 cl)", CIQUAL)["masse_g"], 200)
        self.assertEqual(estimate_ingredient("100 g de crème fraîche épaisse", CIQUAL)["code_ciqual"], "19410")

    def test_common_foods_use_their_own_ciqual_codes_and_units(self):
        cases = {
            "12.5 cl de vin blanc": ("5215", 125),
            "4 pommes de terre": ("4023", 592),
            "3 cuillères à soupe de sauce soja": ("11104", 45),
            "200 g de lardons": ("28501", 200),
            "4 blancs de poulet": ("36017", 600),
            "2 jaunes d'oeuf": ("22002", 34),
            "200 g de pâtes": ("9810", 200),
            "1 bouquet garni": ("11070", 3),
            "1 boîte de concentré de tomates": ("20068", 70),
            "3 cuillères à soupe de moutarde": ("11013", 45),
        }
        for label, (code, grams) in cases.items():
            with self.subTest(label=label):
                result = estimate_ingredient(label, CIQUAL)
                self.assertEqual(result["code_ciqual"], code)
                self.assertEqual(result["masse_g"], grams)
        self.assertEqual(estimate_ingredient("crème fraîche", CIQUAL)["masse_g"], 100)

    def test_unspecified_rice_is_raw_unless_explicitly_cooked(self):
        raw = estimate_ingredient("200 g de riz", CIQUAL)
        cooked = estimate_ingredient("200 g de riz cuit", CIQUAL)
        self.assertEqual(raw["kcal"], 700)
        self.assertEqual(raw["hypothese_aliment"], "riz_blanc_cru_par_defaut")
        self.assertEqual(cooked["kcal"], 310)

    def test_composite_food_is_not_mistaken_for_one_ingredient(self):
        self.assertNotEqual(estimate_ingredient("100 g de saucisson à l'ail", CIQUAL)["code_ciqual"], "11000")
        self.assertNotEqual(estimate_ingredient("100 g de filets d'anchois à l'huile d'olive", CIQUAL)["code_ciqual"], "17270")

    def test_per_person_quantity_cannot_produce_whole_recipe_total(self):
        result = estimate_recipe({"ingredients": ["1 côte de porc par personne"]}, CIQUAL)
        self.assertEqual(result["kcal_total_estime"], "")
        self.assertIn("nombre_personnes_inconnu", result["alertes_quantite"])

    def test_large_pinch_of_salt_is_not_a_hundred_grams(self):
        item = estimate_ingredient("1 grosse pincée de sel", CIQUAL)
        self.assertEqual(item["masse_g"], 0.3)
        self.assertEqual(item["kcal"], 0)

    def test_recipe_total_requires_every_ingredient(self):
        recipe = {"url": "x", "titre": "Test", "ingredients": ["1 poivron rouge", "sel", "poivre"]}
        result = estimate_recipe(recipe, CIQUAL)
        self.assertEqual(result["statut"], "total_estime")
        recipe["ingredients"].append("ingrédient inconnu")
        result = estimate_recipe(recipe, CIQUAL)
        self.assertEqual(result["statut"], "partiel")
        self.assertEqual(result["qualite_estimation"], "unknown")
        self.assertEqual(result["kcal_total_estime"], "")
        self.assertIsNone(estimate_ingredient("ingrédient inconnu", CIQUAL)["kcal"])

    def test_salt_default_and_decimal_volume_are_traceable(self):
        self.assertEqual(estimate_ingredient("sel", CIQUAL)["masse_g"], 5)
        item = estimate_ingredient("1.5 l d'huile de friture", CIQUAL)
        self.assertEqual(item["masse_g"], 1350)
        self.assertGreater(item["kcal"], 0)

    def test_frying_counts_assumed_absorbed_oil(self):
        recipe = {"ingredients": ["1 kg de pomme de terre", "3 l d'huile de friture"]}
        result = estimate_recipe(recipe, CIQUAL)
        self.assertAlmostEqual(result["kcal_total_estime"], 1663.0)

    def test_reported_unit_and_food_matching_errors(self):
        cases = {
            "1 palette de porc demi-sel": ("28009", 1000),
            "3 cuillères de crème fraîche": ("19410", 45),
            "8 petites cuillères de crème fraîche": ("19410", 40),
            "2 cuillères de coulis de tomate": ("20260", 30),
            "24 oignons grelots": ("20239", 360),
            "1 feuille de nori": ("20987", 2.5),
            "25 cl d'eau-de-vie": ("1001", 250),
            "1 cuillère à soupe de sauce d'huître": ("11223", 15),
        }
        for label, (code, grams) in cases.items():
            with self.subTest(label=label):
                result = estimate_ingredient(label, CIQUAL)
                self.assertEqual((result["code_ciqual"], result["masse_g"]), (code, grams))

    def test_missing_ingredient_in_title_flags_total(self):
        recipe = {"titre": "Courgettes farcies au thon", "ingredients": ["1 poivron rouge"]}
        result = estimate_recipe(recipe, CIQUAL)
        self.assertEqual(result["alerte_ingredient_titre"], "thon")
        self.assertEqual(result["statut"], "partiel")
        self.assertEqual(result["kcal_total_estime"], "")

    def test_quantity_ranges_are_averaged_and_water_is_zero_kcal(self):
        beef = estimate_ingredient("1 rôti de boeuf avec son lard entre 800 g et 1 kg", CIQUAL)
        self.assertEqual((beef["masse_g"], beef["code_ciqual"]), (900, "6270"))
        ham = estimate_ingredient("1 jambon frais d'environ 10 à 12 kg", CIQUAL)
        self.assertEqual(ham["masse_g"], 11000)
        water = estimate_ingredient("4 l d'eau de mer ou d'eau salée à 35g/litre", CIQUAL)
        self.assertEqual(water["kcal"], 0)

    def test_specific_cut_and_bread_precede_generic_families(self):
        foods = dict(CIQUAL)
        for code in ("40054", "36201", "36023", "36203", "36206", "34001", "36703", "7259", "7180", "7225", "13033", "20031", "20056", "1006", "26036"):
            foods[code] = {"name": code, "code": code, "kcal_100g": "100"}
        cases = {
            "10 coeurs de canard": ("40054", 250, None),
            "6 aiguillettes de canard": ("36201", 240, None),
            "12 ailes de poulet": ("36023", 882, 1260),
            "8 cuisses de canard": ("36203", 1680, 2400),
            "2 magrets de canard": ("36206", 760, None),
            "4 râbles de lapin": ("34001", 700, 1000),
            "4 pains pour hamburger": ("7259", 260, None),
            "4 pains pour hot dogs": ("7259", 240, None),
            "4 pains pita": ("7180", 320, None),
            "4 pains briochés": ("7225", 240, None),
            "12 olives dénoyautées": ("13033", 60, None),
            "8 feuilles de laitue": ("20031", 80, None),
            "1 boîte de champignons": ("20056", 230, None),
            "1 bouteille de porto": ("1006", 750, None),
            "1 saumon entier": ("26036", 1200, 2000),
            "4 escalopes de poulet (environ 120 g l'une)": ("36017", 480, None),
        }
        for label, (code, edible, gross) in cases.items():
            with self.subTest(label=label):
                result = estimate_ingredient(label, foods)
                self.assertEqual(result["code_ciqual"], code)
                self.assertEqual(result["masse_g"], edible)
                self.assertEqual(result.get("masse_brute_avec_os_g"), gross)

    def test_plural_poultry_does_not_trigger_missing_source_warning(self):
        recipe = {"titre": "Gratin au poulet", "ingredients": ["200 g de poulets"]}
        self.assertEqual(estimate_recipe(recipe, CIQUAL)["alerte_ingredient_titre"], "")

    def test_food_head_wins_over_subingredients_and_fine_units(self):
        foods = dict(CIQUAL)
        for code in ("13033", "26180", "16550", "15202", "30315", "9815", "11052"):
            foods[code] = {"name": code, "code": code, "kcal_100g": "100"}
        cases = {
            "1 verre d'huile d'olive": ("17001", 180),
            "100 g de thon à l'huile d'olive": ("26180", 100),
            "1 cuillère à soupe de graisse de canard": ("16550", 14),
            "4 cuillères à soupe de beurre de cacahuètes": ("15202", 64),
            "16 tranches de chorizo": ("30315", 128),
            "12 feuilles de lasagnes": ("9810", 204),
            "36 feuilles de pâtes à dumplings": ("9815", 360),
            "10 grains de genièvre": ("11052", 2),
            "1 verre de bouillon de volaille": ("25947", 200),
        }
        foods["11174"] = {"name": "Bouillon déshydraté", "code": "11174", "kcal_100g": "193"}
        foods["25947"] = {"name": "Bouillon reconstitué", "code": "25947", "kcal_100g": "7.19"}
        for label, (code, grams) in cases.items():
            with self.subTest(label=label):
                result = estimate_ingredient(label, foods)
                self.assertEqual(result["code_ciqual"], code)
                self.assertAlmostEqual(result["masse_g"], grams)

    def test_source_has_whole_birds_where_title_requests_parts(self):
        recipe = {"titre": "Ailerons de poulet marinés", "ingredients": ["10 poulets"]}
        result = estimate_recipe(recipe, CIQUAL)
        self.assertIn("partie_anatomique", result["alerte_ingredient_titre"])

    def test_bulk_numbers_do_not_multiply_paste_into_kilograms(self):
        paste = estimate_ingredient("70 concentré de tomates", CIQUAL)
        self.assertEqual(paste["masse_g"], 70)
        self.assertEqual(paste["methode"], "nombre_sans_unite_suppose_grammes")
        foods = {**CIQUAL, "26036": {"name": "Saumon cru", "code": "26036", "kcal_100g": "193"}}
        salmon = estimate_ingredient("300 Pavés de saumon", foods)
        self.assertEqual((salmon["masse_g"], salmon["code_ciqual"]), (300, "26036"))
        flour = estimate_ingredient("20 cl de farine", CIQUAL)
        self.assertAlmostEqual(flour["masse_g"], 106)
        oil = estimate_ingredient("1 gousse d'ail et 2cs d'huile d'olive", CIQUAL)
        self.assertEqual(len(oil["composants"]), 2)
        self.assertAlmostEqual(oil["kcal"], 246.0, delta=0.1)


if __name__ == "__main__":
    unittest.main()
