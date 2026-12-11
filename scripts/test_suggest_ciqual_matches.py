"""Checks for deterministic suggestions; approval stays with a reviewer."""

import unittest

from suggest_ciqual_matches import ingredient_query, name_tokens, rank_candidates


class CiqualSuggestionTest(unittest.TestCase):
    def test_quantity_and_units(self):
        self.assertEqual(ingredient_query('"0,5 kg de pommes de terre"'), "pommes de terre")
        self.assertEqual(ingredient_query("2 gousses d ail"), "ail")
        self.assertEqual(ingredient_query("100 g de gruyère"), "gruyere")
        self.assertEqual(ingredient_query("1 cuillère à soupe de moutarde"), "moutarde")
        self.assertEqual(ingredient_query("1 bouquet garni"), "bouquet garni")

    def test_plural_ingredient_matches_singular_food(self):
        self.assertEqual(name_tokens("oignons"), name_tokens("oignon"))

    def test_candidates_use_food_name_not_random_composite(self):
        foods = [
            {"code": "1", "name": "Oignon, cru"},
            {"code": "2", "name": "Salade composée à l'oignon, avec sauce"},
            {"code": "3", "name": "Carotte, crue"},
            {"code": "4", "name": "Crevette bouquet, cuite"},
        ]
        index = {}
        for position, food in enumerate(foods):
            for token in name_tokens(food["name"].split(",", 1)[0]):
                index.setdefault(token, set()).add(position)
        results = rank_candidates("oignon", foods, index)
        self.assertEqual(results[0][1]["code"], "1")
        self.assertEqual(rank_candidates("inconnu", foods, index), [])
        self.assertEqual(rank_candidates("bouquet garni", foods, index), [])


if __name__ == "__main__":
    unittest.main()
