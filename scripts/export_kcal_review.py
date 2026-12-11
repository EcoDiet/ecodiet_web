"""Export readable kcal estimates and independently flag suspicious inputs.

Checks arithmetic, dimensions, food identity and source warnings. Passing these
checks is not nutritional validation. Original labels and estimates are kept.
"""

import argparse
import csv
import json
import math
import re
from collections import Counter
from pathlib import Path

from audit_ai_data import explicit_grams
from suggest_ciqual_matches import ingredient_query, normalize, read_ciqual


def audit_rows(rows, foods):
    findings = []

    def flag(row, item, kind, message, priority="a_revoir"):
        findings.append({"priorite": priority, "controle": kind, "titre": row["titre"],
                         "ingredient": item.get("ingredient", ""), "masse_g": item.get("masse_g", ""),
                         "kcal": item.get("kcal", row["kcal_total_estime"]),
                         "detail": message, "url": row["url"]})

    for row in rows:
        items = json.loads(row["details_json"])
        total = sum(x["kcal"] or 0 for x in items)
        reported = row.get("kcal_sous_total_estime", row["kcal_total_estime"])
        if abs(total - float(reported)) > 0.051:
            flag(row, {}, "somme", "Total different de la somme des ingredients", "erreur")
        if row.get("alerte_ingredient_titre"):
            flag(row, {}, "source", row["alerte_ingredient_titre"])
        if row.get("alertes_quantite"):
            flag(row, {}, "quantite", row["alertes_quantite"])
        if float(reported) < 200 or float(reported) > 10000:
            flag(row, {}, "total_extreme", "Total faible ou eleve a examiner; pas necessairement une erreur")
        for item in items:
            grams, kcal = item["masse_g"], item["kcal"]
            if item.get("statut") == "non_resolu":
                flag(row, item, "unknown", "Aliment non identifie; energie inconnue, pas zero")
                continue
            label = ingredient_query(item["ingredient"])
            name = normalize(foods.get(item.get("code_ciqual"), {}).get("name", ""))
            if not all(math.isfinite(x) and x >= 0 for x in (grams, kcal)):
                flag(row, item, "nombre", "Masse ou energie negative/non finie", "erreur")
            if grams > 0 and kcal / grams > 10:
                flag(row, item, "densite", "Densite superieure a 1000 kcal/100 g", "erreur")
            if grams > 20000 and explicit_grams(item["ingredient"]) is None:
                flag(row, item, "masse_extreme", "Masse inferee superieure a 20 kg", "erreur")
            density = item.get("kcal_100g_utilise", 0)
            rounding_bound = 0.006 + 0.005 * density / 100 + grams * 0.00005
            if abs(grams * density / 100 - kcal) > rounding_bound:
                flag(row, item, "calcul", "Energie incoherente avec masse et densite", "erreur")
            explicit = explicit_grams(item["ingredient"])
            measured = item.get("masse_brute_avec_os_g", item.get("masse_g_indiquee_avant_cuisson", grams))
            if explicit is not None and abs(explicit - measured) > 0.1 and not item.get("composants"):
                flag(row, item, "masse_explicite", "La masse indiquee a ete modifiee", "erreur")
            if item.get("source_estimation") == "proxy_generique_faible_confiance":
                flag(row, item, "proxy_generique", "Aliment non identifie; 150 kcal/100 g ne constitue pas un match")
            if item.get("source_estimation") == "ciqual_proxy_aliment_proche":
                flag(row, item, "proxy_proche", item["hypothese_aliment"])
            if item.get("methode") == "nombre_sans_unite_suppose_grammes":
                flag(row, item, "unite_absente", "Nombre sans unite interprete comme des grammes; source a verifier")
            if re.search(r"\b(?:genievre|genevrier|cardamome|badiane)\b", label) and grams > 20:
                flag(row, item, "epice_masse", "Quantite d'epice anormalement elevee")
            if re.match(r"^huile\b|^(?:verres?|tasses?|bols?) d huile\b", label) and name and "huile" not in name:
                flag(row, item, "identite_huile", "Une huile a ete associee a un autre aliment", "erreur")
            if label.startswith("graisse") and name and "graisse" not in name:
                flag(row, item, "identite_graisse", "Une graisse a ete associee a un autre aliment", "erreur")
            if re.search(r"\bcuit(?:e|s|es)?\b", label) and re.search(r"\bcru(?:e|s|es)?\b", name):
                flag(row, item, "etat", "Ingredient explicitement cuit associe a un aliment cru")
            if any(x in item.get("hypothese_aliment", "") for x in ("rendement_comestible_", "masse_brute_possible_")):
                flag(row, item, "rendement", item["hypothese_aliment"])
    findings.sort(key=lambda r: (r["priorite"] != "erreur", -float(r["kcal"] or 0)))
    return findings


def write_csv(path, rows):
    with path.open("w", encoding="utf-8-sig", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)


def export(data_dir):
    with (data_dir / "ai_kcal_estimates_1000_complet.csv").open(encoding="utf-8-sig", newline="") as stream:
        rows = list(csv.DictReader(stream))
    foods = {food["code"]: food for food in read_ciqual(data_dir / "table-ciqual-2025.xlsx")}
    findings = audit_rows(rows, foods)
    # Do not publish a readable review file when arithmetic or identity checks fail.
    errors = [x for x in findings if x["priorite"] == "erreur"]
    if errors:
        write_csv(data_dir / "ai_kcal_audit.csv", findings)
        raise ValueError(f"{len(errors)} blocking audit errors; see ai_kcal_audit.csv")
    readable, queue, ingredient_rows = [], [], []
    for row in rows:
        parts = []
        for item in json.loads(row["details_json"]):
            marker = " [PROXY 150 kcal/100g]" if item.get("source_estimation") == "proxy_generique_faible_confiance" else ""
            if item.get("source_estimation") == "ciqual_proxy_aliment_proche":
                marker = " [ALIMENT PROCHE : " + item["hypothese_aliment"] + "]"
            if item.get("statut") == "non_resolu":
                marker = " [UNKNOWN : kcal non determinees]"
            food = foods.get(item.get("code_ciqual"), {})
            marker += f" [Ciqual {item.get('code_ciqual', '')} : {food.get('name', 'non identifie')}]"
            gross = f" (brut avec os {item['masse_brute_avec_os_g']} g)" if "masse_brute_avec_os_g" in item else ""
            ingredient_rows.append({"titre": row["titre"], "url": row["url"], **{k: item.get(k, "") for k in ("ingredient", "statut", "masse_g", "masse_brute_avec_os_g", "code_ciqual", "kcal_100g_utilise", "kcal", "source_estimation", "methode", "hypothese_aliment")}, "nom_ciqual": food.get("name", ""), "composants_json": json.dumps(item.get("composants", []), ensure_ascii=False)})
            parts.append(f"{item['ingredient']} : {item['masse_g']} g{gross} ; {item['kcal']} kcal{marker}")
            if item.get("statut") == "non_resolu":
                queue.append({"titre": row["titre"], "url": row["url"], "ingredient": item["ingredient"],
                              "masse_estimee_g": item["masse_g"], "kcal_estimees": item["kcal"],
                              "hypothese": item["hypothese_aliment"], "methode": item["methode"],
                              "kcal_total_plat": row["kcal_total_estime"]})
        readable.append({**{key: row.get(key, "") for key in ("titre", "statut", "kcal_total_estime", "kcal_sous_total_estime", "ingredients_non_resolus", "qualite_estimation",
                          "alerte_ingredient_titre", "alertes_quantite", "ingredients_proxy_generique", "kcal_proxy_generique",
                          "ingredients_proxy_proche", "kcal_proxy_proche")},
                         "details_ingredients": " | ".join(parts), "url": row["url"]})
    write_csv(data_dir / "ai_kcal_verification.csv", readable)
    write_csv(data_dir / "ai_kcal_ingredients_verification.csv", ingredient_rows)
    if queue:
        write_csv(data_dir / "ai_estimations_a_revoir.csv", sorted(queue, key=lambda x: -(x["kcal_estimees"] or 0)))
    if findings:
        write_csv(data_dir / "ai_kcal_audit.csv", findings)
    return {"recipes": len(rows), "blocking_errors": len(errors),
            "review_findings": dict(Counter(x["controle"] for x in findings))}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--data-dir", type=Path, default=Path(__file__).resolve().parents[2] / "Data")
    args = parser.parse_args()
    print(json.dumps(export(args.data_dir), ensure_ascii=False, indent=2))
