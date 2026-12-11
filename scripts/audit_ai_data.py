"""Audit the local EcoDiet DIM/FACT exports before building recommendations.

Usage: python3 scripts/audit_ai_data.py [--data-dir ../Data]
The output is JSON so the same checks can be compared after each data import.
"""

import argparse
import csv
import io
import json
import re
import unicodedata
from collections import Counter, defaultdict
from pathlib import Path
from statistics import median
from zipfile import ZipFile


# These patterns only generate review hints. They are not medical or legal
# allergen labels and must never be treated as a safety certificate.
ALLERGEN_HINTS = {
    "arachide": r"\b(?:arachides?|cacahuetes?|peanuts?)\b",
    "celeri": r"\bceleri\b",
    "crustaces": r"\b(?:crevettes?|gambas|crabes?|homards?|langoustines?|ecrevisses?)\b",
    "fruits_a_coque": r"\b(?:amandes?|noisettes?|pistaches?|cajou|pecans?|macadamias?|noix(?!\s+de\s+(?:coco|muscade)))\b",
    "gluten": r"\b(?:ble|seigle|orge|epeautre|semoule|couscous|chapelure|pates|pain)\b",
    "lactose": r"\b(?:lait(?!\s+(?:de|d)\s+(?:coco|soja|amande|avoine|riz))|beurre(?!\s+de\s+(?:cacahuete|arachide|coco))|creme(?!\s+(?:de|d)\s+(?:coco|soja|amande|avoine|riz))|fromage|yaourt|mozzarella|parmesan|gruyere|emmental|feta|ricotta)\b",
    "mollusques": r"\b(?:moules?|huitres?|calamars?|poulpes?|seiches?|coquilles?\s+saint\s+jacques)\b",
    "moutarde": r"\bmoutarde\b",
    "oeuf": r"\b(?:oeufs?|mayonnaise)\b",
    "poisson": r"\b(?:poissons?|saumon|thon|cabillaud|merlu|sardines?|anchois|truites?|colin)\b",
    "sesame": r"\b(?:sesame|tahini|tahin)\b",
    "soja": r"\b(?:soja|tofu|tempeh|miso)\b",
    "sulfites": r"\b(?:vin|vins|sulfites?)\b",
}
MASS_AT_START = re.compile(r'^\s*["“]?\s*(\d+(?:[.,]\d+)?)\s*(kg|grammes?|gr|g)\b', re.I)


def normalize(text):
    text = unicodedata.normalize("NFKD", text.lower().replace("œ", "oe").replace("æ", "ae"))
    return "".join(char for char in text if not unicodedata.combining(char)).replace("'", " ")


def allergen_hints(label):
    value = normalize(label)
    return {name for name, pattern in ALLERGEN_HINTS.items() if re.search(pattern, value)}


def explicit_grams(label):
    """Return only a leading explicit g/kg mass; units and portions need review."""
    match = MASS_AT_START.match(label)
    if not match:
        return None
    quantity = float(match.group(1).replace(",", "."))
    return quantity * (1000 if match.group(2).lower() == "kg" else 1)


def read_csv(archive, name):
    with archive.open(name) as raw:
        return list(csv.DictReader(io.TextIOWrapper(raw, encoding="utf-8-sig")))


def audit(data_dir):
    with ZipFile(data_dir / "FACT.zip") as facts, ZipFile(data_dir / "DIM.zip") as dims:
        base = read_csv(facts, "FACT_RECETTE_BASE.csv")
        ingredients = read_csv(facts, "FACT_INGREDIENTS_RECETTE.csv")
        allergens = read_csv(facts, "FACT_RECETTE_ALLERGENE.csv")
        regimes = read_csv(facts, "FACT_RECETTE_REGIME.csv")
        types = read_csv(facts, "FACT_RECETTE_TYPE_PLAT.csv")
        ingredient_dim = read_csv(dims, "DIM_INGREDIENTS.csv")
        regime_labels = {
            row["regime_id"]: row["libelle"]
            for row in read_csv(dims, "DIM_REGIME.csv")
        }
        type_labels = {
            row["type_plat_id"]: row["libelle"]
            for row in read_csv(dims, "DIM_TYPE_PLAT.csv")
        }

    recipe_ids = {row["recette_id"] for row in base}
    ingredient_counts = Counter(row["recette_id"] for row in ingredients)
    labels_by_id = {row["ingredient_id"]: row["nom_ingredient"] for row in ingredient_dim}
    recipes_with_unknown_mass = {
        row["recette_id"] for row in ingredients
        if explicit_grams(labels_by_id.get(row["ingredient_id"], "")) is None
    }
    allergen_counts = Counter(row["recette_id"] for row in allergens)
    regime_by_recipe = {
        row["recette_id"]: regime_labels.get(row["regime_id"], "unknown")
        for row in regimes
    }
    type_by_recipe = {
        row["recette_id"]: type_labels.get(row["type_plat_id"], "unknown")
        for row in types
    }
    diet_by_meal = defaultdict(Counter)
    for recipe_id in sorted(recipe_ids):
        diet_by_meal[type_by_recipe.get(recipe_id, "unknown")][
            regime_by_recipe.get(recipe_id, "unknown")
        ] += 1

    fact_fields = set().union(
        *(set(rows[0]) for rows in (base, ingredients, allergens, regimes, types) if rows)
    )
    nutrition_fields = sorted(
        field for field in fact_fields
        if any(term in field.lower() for term in ("kcal", "calori", "protein", "proteine"))
    )
    serving_fields = sorted(
        field for field in fact_fields
        if any(term in field.lower() for term in ("portion", "serving", "part"))
    )

    return {
        "source": str(data_dir.resolve()),
        "recipes": len(base),
        "distinct_recipe_ids": len(recipe_ids),
        "ingredient_labels": len(ingredient_dim),
        "ingredient_labels_with_explicit_mass": sum(
            explicit_grams(row["nom_ingredient"]) is not None for row in ingredient_dim
        ),
        "recipes_with_all_ingredient_masses_explicit": len(
            recipe_ids - recipes_with_unknown_mass
        ),
        "recipes_without_ingredients": len(recipe_ids - set(ingredient_counts)),
        "ingredient_links_per_recipe": {
            "min": min(ingredient_counts.values(), default=0),
            "median": median(ingredient_counts.values()) if ingredient_counts else 0,
            "max": max(ingredient_counts.values(), default=0),
        },
        "recipes_without_allergen_rows": len(recipe_ids - set(allergen_counts)),
        "recipes_with_multiple_allergen_rows": sum(
            count > 1 for count in allergen_counts.values()
        ),
        "recipes_with_zero_duration": sum(
            int(row["duree_minute"]) == 0 for row in base
        ),
        "diet_counts": dict(sorted(Counter(regime_by_recipe.values()).items())),
        "meal_type_counts": dict(sorted(Counter(type_by_recipe.values()).items())),
        "diet_by_meal_type": {
            meal: dict(sorted(counts.items()))
            for meal, counts in sorted(diet_by_meal.items())
        },
        "orphan_fact_rows": {
            "ingredients": sum(row["recette_id"] not in recipe_ids for row in ingredients),
            "allergens": sum(row["recette_id"] not in recipe_ids for row in allergens),
            "regimes": sum(row["recette_id"] not in recipe_ids for row in regimes),
            "meal_types": sum(row["recette_id"] not in recipe_ids for row in types),
        },
        "nutrition_fields_in_facts": nutrition_fields,
        "serving_fields_in_facts": serving_fields,
        "ciqual_file_present": (data_dir / "table-ciqual-2025.xlsx").is_file(),
    }


def write_review_queue(data_dir, output):
    """Export every recipe for manual allergen and portion verification."""
    with ZipFile(data_dir / "FACT.zip") as facts, ZipFile(data_dir / "DIM.zip") as dims:
        base = read_csv(facts, "FACT_RECETTE_BASE.csv")
        ingredient_links = read_csv(facts, "FACT_INGREDIENTS_RECETTE.csv")
        allergen_links = read_csv(facts, "FACT_RECETTE_ALLERGENE.csv")
        regime_links = read_csv(facts, "FACT_RECETTE_REGIME.csv")
        type_links = read_csv(facts, "FACT_RECETTE_TYPE_PLAT.csv")
        ingredient_labels = {
            row["ingredient_id"]: row["nom_ingredient"]
            for row in read_csv(dims, "DIM_INGREDIENTS.csv")
        }
        allergen_labels = {
            row["allergene_id"]: row["libelle"]
            for row in read_csv(dims, "DIM_ALLERGENE.csv")
        }
        regime_labels = {
            row["regime_id"]: row["libelle"]
            for row in read_csv(dims, "DIM_REGIME.csv")
        }
        type_labels = {
            row["type_plat_id"]: row["libelle"]
            for row in read_csv(dims, "DIM_TYPE_PLAT.csv")
        }

    ingredients = defaultdict(list)
    allergens = defaultdict(list)
    for row in ingredient_links:
        ingredients[row["recette_id"]].append(
            ingredient_labels.get(row["ingredient_id"], "")
        )
    for row in allergen_links:
        allergens[row["recette_id"]].append(
            allergen_labels.get(row["allergene_id"], "")
        )
    regimes = {
        row["recette_id"]: regime_labels.get(row["regime_id"], "")
        for row in regime_links
    }
    types = {
        row["recette_id"]: type_labels.get(row["type_plat_id"], "")
        for row in type_links
    }
    fields = [
        "recette_id", "titre", "type_plat", "regime", "duree_minute",
        "priorite_revue", "allergenes_actuels", "indices_allergenes_ingredients",
        "indices_absents_des_etiquettes", "ingredients_sans_masse_explicite",
        "ingredients_bruts", "allergenes_verifies",
        "statut_verification_allergenes", "nombre_portions_verifie",
    ]
    rows = []
    for row in base:
        recipe_id = row["recette_id"]
        current = set(allergens[recipe_id])
        hints = set().union(*(allergen_hints(label) for label in ingredients[recipe_id]))
        missing = hints - current
        without_mass = sum(explicit_grams(label) is None for label in ingredients[recipe_id])
        priority = "haute" if missing or not current else "normale"
        rows.append({
            "recette_id": recipe_id,
            "titre": row["titre"],
            "type_plat": types.get(recipe_id, ""),
            "regime": regimes.get(recipe_id, ""),
            "duree_minute": row["duree_minute"],
            "priorite_revue": priority,
            "allergenes_actuels": " | ".join(sorted(current)),
            "indices_allergenes_ingredients": " | ".join(sorted(hints)),
            "indices_absents_des_etiquettes": " | ".join(sorted(missing)),
            "ingredients_sans_masse_explicite": without_mass,
            "ingredients_bruts": " | ".join(ingredients[recipe_id]),
        })
    rows.sort(key=lambda row: (row["priorite_revue"] != "haute", row["titre"]))
    output.parent.mkdir(parents=True, exist_ok=True)
    if output.exists():
        raise FileExistsError(f"Refusing to overwrite an existing review file: {output}")
    with output.open("w", encoding="utf-8-sig", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=fields)
        writer.writeheader()
        writer.writerows(rows)
    return {
        "recipes_needing_allergen_review": sum(row["priorite_revue"] == "haute" for row in rows),
        "recipes_with_ingredient_hints_missing_from_labels": sum(bool(row["indices_absents_des_etiquettes"]) for row in rows),
    }


def write_ingredient_review(data_dir, output):
    """Export all raw ingredient labels for quantity and Ciqual mapping review."""
    with ZipFile(data_dir / "DIM.zip") as dims, ZipFile(data_dir / "FACT.zip") as facts:
        labels = read_csv(dims, "DIM_INGREDIENTS.csv")
        links = read_csv(facts, "FACT_INGREDIENTS_RECETTE.csv")
    frequency = Counter(row["ingredient_id"] for row in links)
    fields = [
        "ingredient_id", "apparitions_recettes", "libelle_brut", "masse_explicite_g",
        "masse_verifiee_g", "code_ciqual_verifie", "statut_verification",
    ]
    labels.sort(key=lambda row: (-frequency[row["ingredient_id"]], row["nom_ingredient"]))
    output.parent.mkdir(parents=True, exist_ok=True)
    if output.exists():
        raise FileExistsError(f"Refusing to overwrite an existing review file: {output}")
    with output.open("w", encoding="utf-8-sig", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=fields)
        writer.writeheader()
        for row in labels:
            mass = explicit_grams(row["nom_ingredient"])
            writer.writerow({
                "ingredient_id": row["ingredient_id"],
                "apparitions_recettes": frequency[row["ingredient_id"]],
                "libelle_brut": row["nom_ingredient"],
                "masse_explicite_g": "" if mass is None else f"{mass:g}",
            })
    return {
        "ingredient_labels_with_explicit_mass": sum(
            explicit_grams(row["nom_ingredient"]) is not None for row in labels
        ),
        "ingredient_labels_to_review": len(labels),
    }


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--data-dir", type=Path,
        default=Path(__file__).resolve().parents[2] / "Data",
    )
    parser.add_argument("--review-csv", type=Path)
    parser.add_argument("--ingredient-review-csv", type=Path)
    args = parser.parse_args()
    summary = audit(args.data_dir)
    if args.review_csv:
        summary.update(write_review_queue(args.data_dir, args.review_csv))
    if args.ingredient_review_csv:
        summary.update(write_ingredient_review(args.data_dir, args.ingredient_review_csv))
    print(json.dumps(summary, ensure_ascii=False, indent=2))
