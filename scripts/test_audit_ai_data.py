"""Focused checks for the review hints; none of these certify food safety."""

import unittest

from audit_ai_data import allergen_hints, explicit_grams


class AuditHintsTest(unittest.TestCase):
    def test_explicit_mass_only(self):
        self.assertEqual(explicit_grams("100 g de gruyère"), 100)
        self.assertEqual(explicit_grams('"0,5 kg de pommes"'), 500)
        self.assertIsNone(explicit_grams("2 boules de mozzarella"))
        self.assertIsNone(explicit_grams("1 cuillère à soupe de moutarde"))

    def test_multiple_hints_and_plant_substitutes(self):
        self.assertEqual(allergen_hints("100 g de pâtes au saumon"), {"gluten", "poisson"})
        self.assertEqual(allergen_hints("2 œufs"), {"oeuf"})
        self.assertEqual(allergen_hints("lait d'amande"), {"fruits_a_coque"})
        self.assertEqual(allergen_hints("lait de soja"), {"soja"})
        self.assertEqual(allergen_hints("noix de coco"), set())
        self.assertEqual(allergen_hints("beurre de cacahuète"), {"arachide"})


if __name__ == "__main__":
    unittest.main()
