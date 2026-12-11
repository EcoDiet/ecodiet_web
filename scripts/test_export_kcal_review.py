"""An audit must reject plausible-looking but inconsistent nutrition rows."""

import json
import unittest

from export_kcal_review import audit_rows


class KcalAuditTest(unittest.TestCase):
    def row(self, item, total):
        return {"titre": "Test", "url": "test", "kcal_total_estime": str(total),
                "details_json": json.dumps([item])}

    def test_oil_cannot_be_olives_even_if_arithmetic_is_correct(self):
        item = {"ingredient": "100 g d'huile d'olive", "masse_g": 100,
                "kcal": 164, "kcal_100g_utilise": 164, "code_ciqual": "olive"}
        findings = audit_rows([self.row(item, 164)], {"olive": {"name": "Olive verte"}})
        self.assertIn("identite_huile", [x["controle"] for x in findings if x["priorite"] == "erreur"])

    def test_mass_rounding_is_allowed_but_missing_energy_is_not(self):
        item = {"ingredient": "2 cuillères à café de beurre", "masse_g": 9.33,
                "kcal": 68.23, "kcal_100g_utilise": 731, "code_ciqual": "beurre"}
        foods = {"beurre": {"name": "Beurre"}}
        findings = audit_rows([self.row(item, 68.2)], foods)
        self.assertFalse(any(x["priorite"] == "erreur" for x in findings))
        item["kcal"] = 0
        findings = audit_rows([self.row(item, 0)], foods)
        self.assertIn("calcul", [x["controle"] for x in findings if x["priorite"] == "erreur"])


if __name__ == "__main__":
    unittest.main()
