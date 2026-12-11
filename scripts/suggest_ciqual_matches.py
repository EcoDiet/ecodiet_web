"""Suggest Ciqual codes for frequent raw ingredients; a human must approve them.

Usage: python3 scripts/suggest_ciqual_matches.py --output ../Data/new_ciqual_review.csv
The score is text similarity, not nutritional confidence or a verified match.
"""

import argparse
import csv
import re
import unicodedata
from collections import Counter, defaultdict
from difflib import SequenceMatcher
from pathlib import Path
from xml.etree import ElementTree
from zipfile import ZipFile

from audit_ai_data import explicit_grams, read_csv


NS = {"x": "http://schemas.openxmlformats.org/spreadsheetml/2006/main"}
STOP_WORDS = {"d", "de", "des", "du", "la", "le", "les", "l", "a", "au", "aux", "et"}
AMBIGUOUS_NAMES = {
    "sel", "huile", "beurre", "farine", "viande", "poisson", "fromage",
    "creme", "lait", "pain", "pate",
}
UNITS = re.compile(
    r"^(?:kg|g|gr|grammes?|ml|cl|dl|l|litres?|cuilleres?|c|"
    r"boites?|bouteilles?|sachets?|gousses?|tranches?|morceaux?|"
    r"boules?|bouquets?|branches?|pots?|paquets?|poignees?|pincees?)\b"
)


def normalize(text):
    text = text.lower().replace("œ", "oe").replace("æ", "ae")
    text = unicodedata.normalize("NFKD", text)
    text = "".join(char for char in text if not unicodedata.combining(char))
    text = re.sub(r"\bd(olive|ail|oignon)\b", r"d \1", text)
    return re.sub(r"\s+", " ", re.sub(r"[^a-z0-9]+", " ", text)).strip()


def ingredient_query(raw):
    """Remove only obvious quantity/unit prefixes; leave uncertain names visible."""
    value = raw.strip(' "“”')
    value = re.sub(r"^\d+(?:[.,]\d+)?\s*", "", value)
    value = normalize(value.split(", ", 1)[0].split("(", 1)[0])
    for _ in range(2):
        if value.startswith("bouquet garni"):
            break
        value = UNITS.sub("", value).strip()
        value = re.sub(r"^a (?:soupe|cafe|the)\b\s*", "", value)
        value = re.sub(r"^(?:de|d|du|des|la|le|l)\b\s*", "", value)
    return value


def name_tokens(value):
    words = set(normalize(value).split()) - STOP_WORDS
    return {
        word[:-1] if len(word) > 4 and word.endswith("s") and word not in {"mais", "pois", "gris"} else word
        for word in words
    }


def read_ciqual(path):
    """Read the first Ciqual sheet without an external XLSX dependency."""
    with ZipFile(path) as book:
        strings = []
        if "xl/sharedStrings.xml" in book.namelist():
            shared = ElementTree.fromstring(book.read("xl/sharedStrings.xml"))
            strings = [
                "".join(node.itertext()) for node in shared.findall("x:si", NS)
            ]
        sheet = ElementTree.fromstring(book.read("xl/worksheets/sheet1.xml"))
        for row in sheet.findall(".//x:sheetData/x:row", NS)[1:]:
            values = {}
            for cell in row.findall("x:c", NS):
                ref = re.match(r"[A-Z]+", cell.get("r", ""))
                value = cell.find("x:v", NS)
                if ref is None or value is None:
                    continue
                raw = value.text or ""
                values[ref.group()] = strings[int(raw)] if cell.get("t") == "s" else raw
            if values.get("A") and values.get("B"):
                yield {
                    "code": values["A"], "name": values["B"],
                    "kcal_100g": values.get("G", ""),
                    "protein_100g": values.get("J", ""),
                }


def rank_candidates(query, foods, index, limit=3):
    tokens = name_tokens(query)
    if not tokens:
        return []
    possible = set().union(*(index.get(token, set()) for token in tokens))
    scored = []
    query_name = " ".join(sorted(tokens))
    for position in possible:
        food = foods[position]
        primary = food["name"].split(",", 1)[0]
        candidate_tokens = name_tokens(primary)
        common = len(tokens & candidate_tokens)
        if not common or (len(tokens) > 1 and common < len(tokens)):
            continue
        overlap = 2 * common / (len(tokens) + len(candidate_tokens))
        orderless = " ".join(sorted(candidate_tokens))
        sequence = SequenceMatcher(None, query_name, orderless).ratio()
        score = 0.65 * overlap + 0.35 * sequence
        if score < 0.55:
            continue
        scored.append((score, food))
    scored.sort(key=lambda result: (-result[0], result[1]["name"]))
    return scored[:limit]


def suggest(data_dir, output, limit):
    with ZipFile(data_dir / "DIM.zip") as dims, ZipFile(data_dir / "FACT.zip") as facts:
        ingredients = read_csv(dims, "DIM_INGREDIENTS.csv")
        links = read_csv(facts, "FACT_INGREDIENTS_RECETTE.csv")
    frequency = Counter(row["ingredient_id"] for row in links)
    ingredients.sort(key=lambda row: (-frequency[row["ingredient_id"]], row["nom_ingredient"]))
    foods = list(read_ciqual(data_dir / "table-ciqual-2025.xlsx"))
    index = defaultdict(set)
    for position, food in enumerate(foods):
        for token in name_tokens(food["name"].split(",", 1)[0]):
            index[token].add(position)

    fields = ["ingredient_id", "apparitions_recettes", "libelle_brut", "nom_recherche", "masse_explicite_g", "statut_suggestion"]
    for number in range(1, 4):
        fields.extend((f"ciqual_code_{number}", f"ciqual_aliment_{number}",
                       f"ciqual_kcal_100g_{number}", f"ciqual_proteines_100g_{number}",
                       f"score_texte_{number}"))
    fields.extend(("code_ciqual_verifie", "masse_verifiee_g", "statut_verification"))
    output.parent.mkdir(parents=True, exist_ok=True)
    if output.exists():
        raise FileExistsError(f"Refusing to overwrite an existing review file: {output}")
    with output.open("w", encoding="utf-8-sig", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=fields)
        writer.writeheader()
        for ingredient in ingredients[:limit]:
            raw = ingredient["nom_ingredient"]
            query = ingredient_query(raw)
            mass = explicit_grams(raw)
            result = {
                "ingredient_id": ingredient["ingredient_id"],
                "apparitions_recettes": frequency[ingredient["ingredient_id"]],
                "libelle_brut": raw,
                "nom_recherche": query,
                "masse_explicite_g": "" if mass is None else f"{mass:g}",
                "statut_suggestion": "nom_trop_generique" if query in AMBIGUOUS_NAMES else "a_verifier",
            }
            candidates = [] if query in AMBIGUOUS_NAMES else rank_candidates(query, foods, index)
            if not candidates and query not in AMBIGUOUS_NAMES:
                result["statut_suggestion"] = "aucun_candidat"
            for number, (score, food) in enumerate(candidates, 1):
                result[f"ciqual_code_{number}"] = food["code"]
                result[f"ciqual_aliment_{number}"] = food["name"]
                result[f"ciqual_kcal_100g_{number}"] = food["kcal_100g"]
                result[f"ciqual_proteines_100g_{number}"] = food["protein_100g"]
                result[f"score_texte_{number}"] = f"{score:.3f}"
            writer.writerow(result)
    return len(foods), min(limit, len(ingredients))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--data-dir", type=Path, default=Path(__file__).resolve().parents[2] / "Data")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--limit", type=int, default=200)
    args = parser.parse_args()
    if args.limit < 1:
        parser.error("--limit must be positive")
    food_count, row_count = suggest(args.data_dir, args.output, args.limit)
    print(f"Ciqual foods: {food_count}; review rows: {row_count}; output: {args.output}")
