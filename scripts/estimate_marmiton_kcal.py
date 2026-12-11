"""Traceable approximate kcal estimates for the raw Marmiton export.

This is a pilot for quantity inference, not a certified nutrition database.
Unrecognized ingredients retain unknown energy and block complete totals. The report
estimates kcal for the whole recipe and records the assumptions used.
"""

import argparse
import csv
import json
import re
import unicodedata
from collections import Counter
from pathlib import Path

from audit_ai_data import explicit_grams
from suggest_ciqual_matches import ingredient_query, normalize, read_ciqual
from estimate_marmiton_fallback import FoodRule, estimate_fallback


# Curated food meanings, with Ciqual 2025 codes from the local workbook.
FOODS = {
    "poivron_rouge": "20087", "poivron_vert": "20085",
    "poivron_jaune": "20168", "poivron": "20041",
    "sel": "11017", "poivre": "11015", "oignon": "20239",
    "ail": "11000", "oeuf": "22000", "tomate": "20385",
    "pomme_de_terre": "4023", "huile_olive": "17270",
    "huile_vegetale": "17001", "huile_tournesol": "17440",
    "huile_colza": "17130", "beurre": "16414",
    "carotte": "20009", "riz_blanc": "9100",
    "riz_blanc_cuit": "9104",
    "farine_ble": "9436", "lait_demi_ecreme": "19033",
    "lait_entier": "19016", "lait_ecreme": "19050",
    "eau": "18066", "echalote": "20097",
    "creme_fraiche": "19410", "creme_fraiche_legere": "19431",
    "thym": "11070", "thym_seche": "11038", "persil": "11014",
    "bouquet_garni": "11070", "vin_blanc": "5215",
    "gruyere_rape": "12114", "moutarde": "11013",
    "herbes_provence": "11060", "citron": "13009",
    "sauce_soja": "11104", "sucre": "31016",
    "concentre_tomate": "20068", "lardons": "28501",
    "lardons_fumes": "28720", "curry": "11005",
    "champignons_paris": "20056", "muscade": "11048",
    "laurier": "11053", "blanc_poulet": "36017",
    "miel": "31008", "courgette": "20020",
    "paprika": "11049", "cumin": "11042",
    "basilic": "11033", "parmesan": "12120",
    "poireau": "20039", "jaune_oeuf": "22002",
    "chapelure": "7500", "jambon_cuit": "28910",
    "clou_girofle": "11052", "fromage_rape": "12775",
    "mozzarella": "19590", "curcuma": "11089",
    "champignons": "20056", "boeuf_hache": "6254",
    "pates_seches": "9810", "creme_liquide": "19417",
    "pomme_de_terre_cuite": "4028", "oeuf_cuit": "22010",
}

# Edible grams for one ordinary unit. USDA references are linked in README.
UNIT_GRAMS = {
    "poivron_rouge": 119, "poivron_vert": 119,
    "poivron_jaune": 119, "poivron": 119,
    "oignon": 110, "ail": 3, "oeuf": 50, "tomate": 123,
    "carotte": 61, "echalote": 25,
    "pomme_de_terre": 148, "citron": 58,
    "courgette": 196, "champignons_paris": 20,
    "blanc_poulet": 150,
    "poireau": 100, "jaune_oeuf": 17,
    "mozzarella": 125,
    "pomme_de_terre_cuite": 148, "oeuf_cuit": 50,
}
# Edible grams for a level tablespoon. Values without a source are project
# assumptions and remain visible in the ingredient's estimation method.
SPOON_GRAMS = {
    "thym_seche": 3, "persil": 4, "moutarde": 15,
    "herbes_provence": 3, "sauce_soja": 15,
    "sucre": 12.5, "concentre_tomate": 15,
    "curry": 6, "muscade": 6, "miel": 21,
    "paprika": 6, "cumin": 6, "beurre": 14,
    "chapelure": 7, "parmesan": 5,
    "curcuma": 6,
}
DEFAULT_GRAMS = {
    "thym": 1, "thym_seche": 1, "persil": 5,
    "bouquet_garni": 3, "vin_blanc": 100,
    "gruyere_rape": 100, "moutarde": 15,
    "herbes_provence": 1, "citron": 58,
    "sauce_soja": 15, "sucre": 5,
    "concentre_tomate": 15, "lardons": 150,
    "lardons_fumes": 150, "curry": 2,
    "champignons_paris": 100, "muscade": 0.5,
    "laurier": 0.2, "miel": 15,
    "courgette": 196, "paprika": 2,
    "cumin": 2, "beurre": 10,
    "basilic": 5, "parmesan": 30,
    "poireau": 100, "chapelure": 30,
    "jambon_cuit": 40, "clou_girofle": 0.2,
    "fromage_rape": 100, "mozzarella": 125,
    "curcuma": 2, "champignons": 100,
    "pates_seches": 100,
}
VOLUME_DENSITY = {"vin_blanc": 1, "sauce_soja": 1.1, "miel": 1.4}
NUMBER = r"(\d+(?:[.,]\d+)?)"
MASS = re.compile(rf"^\s*{NUMBER}\s*(?:kg|grammes?|gr|g)\b")
VOLUME = re.compile(rf"^\s*{NUMBER}\s*(ml|cl|dl|l)\b")
SPOON = re.compile(rf"^\s*{NUMBER}\s*cuilleres?\s+a\s+(soupe|cafe)\b")
SPOON_NO_SIZE = re.compile(rf"^\s*{NUMBER}\s*cuilleres?\s+de\b")
SPOON_UNSPECIFIED = re.compile(rf"^\s*{NUMBER}\s*cuilleres?\s+d\s+huile\b")
DRIZZLE = re.compile(rf"^\s*(?:{NUMBER}\s*)?filets?\s+d\s+huile\b")
PINCH = re.compile(rf"^\s*{NUMBER}\s*pincees?\b")
COUNT = re.compile(rf"^\s*{NUMBER}\b")


def quantity_text(label):
    """Normalize accents without removing decimal dots or commas in amounts."""
    value = unicodedata.normalize("NFKD", label.lower().replace("œ", "oe"))
    value = "".join(char for char in value if not unicodedata.combining(char))
    return re.sub(r"\s+", " ", re.sub(r"[^a-z0-9.,]+", " ", value)).strip()


def food_key(label):
    value = ingredient_query(label)
    if re.search(r"\boignons? grelots?\b", value):
        return None  # smaller pearl onions have their own assumed unit mass
    # Exact phrases are checked before rejecting generic composite-food terms.
    exact = {
        "thym": "thym", "thym frais": "thym", "thym seche": "thym_seche",
        "persil": "persil", "persil frais": "persil",
        "bouquet garni": "bouquet_garni",
        "vin blanc": "vin_blanc", "vin blanc sec": "vin_blanc",
        "gruyere rape": "gruyere_rape",
        "moutarde": "moutarde", "moutarde de dijon": "moutarde",
        "herbes de provence": "herbes_provence",
        "citron": "citron", "citrons": "citron",
        "sauce soja": "sauce_soja",
        "sucre": "sucre", "sucre blanc": "sucre",
        "concentre de tomate": "concentre_tomate",
        "concentre de tomates": "concentre_tomate",
        "lardons": "lardons", "lardon": "lardons",
        "lardons fumes": "lardons_fumes",
        "curry": "curry", "curry en poudre": "curry",
        "champignons de paris": "champignons_paris",
        "champignon de paris": "champignons_paris",
        "muscade": "muscade", "noix de muscade": "muscade",
        "laurier": "laurier", "feuille de laurier": "laurier",
        "feuilles de laurier": "laurier",
        "miel": "miel", "courgette": "courgette",
        "courgettes": "courgette", "paprika": "paprika",
        "cumin": "cumin",
        "basilic": "basilic", "basilic frais": "basilic",
        "parmesan": "parmesan", "parmesan rape": "parmesan",
        "poireau": "poireau", "poireaux": "poireau",
        "jaune d oeuf": "jaune_oeuf", "jaunes d oeuf": "jaune_oeuf",
        "chapelure": "chapelure", "jambon": "jambon_cuit",
        "jambon blanc": "jambon_cuit", "jambon cuit": "jambon_cuit",
        "clou de girofle": "clou_girofle",
        "clous de girofle": "clou_girofle",
        "fromage rape": "fromage_rape",
        "mozzarella": "mozzarella", "curcuma": "curcuma",
        "champignons": "champignons",
        "boeuf hache": "boeuf_hache",
        "pates": "pates_seches",
        "creme liquide": "creme_liquide",
        "creme fraiche liquide": "creme_liquide",
        "persil hache": "persil",
    }
    if value in exact:
        if value == "thym" and "cuillere" in normalize(label):
            return "thym_seche"
        return exact[value]
    if value in {"blanc de poulet", "blancs de poulet"} and "tranche" not in normalize(label):
        return "blanc_poulet"
    if re.search(r"\bsel\b", value) and re.search(r"\bpoivre\b", value):
        return "sel_poivre" if re.fullmatch(r"(?:de\s+)?(?:sel\s+et\s+poivre|poivre\s+et\s+sel)", value) else None
    # A mixed ingredient or processed food cannot use the raw food's kcal.
    if re.search(r"\b(?:ou|et|bouillon|concentre|coulis|sauce|soupe|puree|farcis?|farcie?s?|melange|facultatif|optionnel|seche?s?|confite?s?|frit(?:e|s|es)?|appertis[e]?s?)\b", value):
        return None
    if re.match(r"^(?:sel|gros sel|fleur de sel)\b", value):
        return "sel"
    if re.match(r"^poivre\b", value):
        if re.search(r"\b(?:cayenne|piment)\b", value):
            return None
        return "poivre"
    if re.match(r"^poivrons?\b", value):
        for color in ("rouge", "vert", "jaune"):
            if re.search(rf"\b{color}s?\b", value):
                return "poivron_" + color
        return "poivron"
    oil_name = re.sub(r"^filets?\s+d\s+", "", value)
    if re.match(r"^huile\s+d\s+olive\b", oil_name):
        return "huile_olive"
    if re.match(r"^huile\s+de\s+tournesol\b", oil_name):
        return "huile_tournesol"
    if re.match(r"^huile\s+de\s+colza\b", oil_name):
        return "huile_colza"
    if re.match(r"^huile(?:\s+vegetale)?$", oil_name):
        return "huile_vegetale"
    if re.fullmatch(r"beurre(?: doux)?", value):
        return "beurre"
    if re.fullmatch(r"(?:farine|farine de ble|farine blanche)", value):
        return "farine_ble"
    if re.fullmatch(r"lait(?: de vache)?", value) or value == "lait demi ecreme":
        return "lait_demi_ecreme"
    if value == "lait entier":
        return "lait_entier"
    if value == "lait ecreme":
        return "lait_ecreme"
    if value == "eau":
        return "eau"
    if re.fullmatch(r"echalotes?", value):
        return "echalote"
    if re.fullmatch(r"creme fraiche(?: epaisse| legere)?", value):
        return "creme_fraiche_legere" if "legere" in value else "creme_fraiche"
    if re.match(r"^pommes?\s+de\s+terre\b", value):
        return "pomme_de_terre_cuite" if re.search(r"\bcuites?\b", value) else "pomme_de_terre"
    if re.match(r"^oeufs?\b", value) and "jaune" not in value and "blanc" not in value:
        return "oeuf_cuit" if re.search(r"\b(?:cuits?|durs?)\b", value) else "oeuf"
    if re.fullmatch(r"riz(?:\s+blanc)?\s+cuit", value):
        return "riz_blanc_cuit"
    if re.fullmatch(r"riz(?:\s+blanc)?(?:\s+cru)?", value):
        return "riz_blanc"
    for key, pattern in (
        ("oignon", r"\boignons?\b"), ("ail", r"\bail\b"),
        ("tomate", r"\btomates?\b"), ("carotte", r"\bcarottes?\b"),
    ):
        if re.match("^" + pattern, value):
            return key
    return None


def quantity_grams(label, key):
    value = quantity_text(label)
    mass = explicit_grams(label)
    if mass is not None:
        return mass, "masse_explicite"
    if key in DEFAULT_GRAMS or key == "blanc_poulet":
        spoon = SPOON.match(value)
        if spoon and key in SPOON_GRAMS:
            count = float(spoon.group(1).replace(",", "."))
            grams = SPOON_GRAMS[key] * (1 if spoon.group(2) == "soupe" else 1 / 3)
            return count * grams, "cuillere_aliment_estimee"
        spoon = SPOON_NO_SIZE.match(value)
        if spoon and key in SPOON_GRAMS:
            count = float(spoon.group(1).replace(",", "."))
            return count * SPOON_GRAMS[key], "cuillere_sans_taille_supposee_a_soupe"
        volume = VOLUME.match(value)
        if volume and key in VOLUME_DENSITY:
            count = float(volume.group(1).replace(",", "."))
            ml = count * {"ml": 1, "cl": 10, "dl": 100, "l": 1000}[volume.group(2)]
            return ml * VOLUME_DENSITY[key], "volume_aliment_estime"
        pinch = PINCH.match(value)
        if pinch and key in {"herbes_provence", "curry", "muscade", "paprika", "cumin", "sucre"}:
            return float(pinch.group(1).replace(",", ".")) * 0.3, "pincee_0_3g_supposee"
        count = COUNT.match(value)
        if count:
            amount = float(count.group(1).replace(",", "."))
            rest = value[count.end():].strip()
            if re.match(r"^bouteilles?\b", rest) and key == "vin_blanc":
                return amount * 750, "bouteille_75cl_supposee"
            if re.match(r"^boites?\b", rest) and key == "concentre_tomate":
                return amount * 70, "boite_concentre_70g_supposee"
            if re.match(r"^sachets?\b", rest) and key == "gruyere_rape":
                return amount * 100, "sachet_gruyere_100g_suppose"
            if re.match(r"^bouquets?\b", rest) and key == "persil":
                return amount * 30, "bouquet_persil_30g_suppose"
            if re.match(r"^branches?\b", rest) and key in {"thym", "laurier", "persil"}:
                return amount * {"thym": 1, "laurier": 0.5, "persil": 2}[key], "branche_estimee"
            if re.match(r"^feuilles?\b", rest) and key == "laurier":
                return amount * 0.2, "feuille_laurier_0_2g_supposee"
            if re.match(r"^morceaux?\b", rest) and key in {"sucre", "beurre"}:
                return amount * {"sucre": 5, "beurre": 10}[key], "morceau_estime"
            if re.match(r"^tranches?\b", rest) and key == "jambon_cuit":
                return amount * 40, "tranche_jambon_40g_supposee"
            if re.match(r"^clous?\b", rest) and key == "clou_girofle":
                return amount * 0.2, "clou_girofle_0_2g_suppose"
            if key == "bouquet_garni" and re.match(r"^bouquets?\s+garnis?\b", rest):
                return amount * 3, "bouquet_garni_3g_proxy_thym"
            if key in UNIT_GRAMS and not re.match(r"^(?:cuillere|boite|sachet|tranche|cl|ml|l|pincee|bouquet|branche|feuille)\b", rest):
                return amount * UNIT_GRAMS[key], "unite_moyenne_estimee"
            return None, "unite_non_convertie"
        if key in DEFAULT_GRAMS:
            return DEFAULT_GRAMS[key], "quantite_absente_hypothese_projet"
        return None, "unite_non_convertie"
    if key in {"farine_ble", "lait_demi_ecreme", "lait_entier", "lait_ecreme",
               "eau", "creme_fraiche", "creme_fraiche_legere", "creme_liquide"}:
        spoon = SPOON.match(value)
        if spoon:
            count = float(spoon.group(1).replace(",", "."))
            tablespoon = spoon.group(2) == "soupe"
            grams = (8 if tablespoon else 8 / 3) if key == "farine_ble" else (15 if tablespoon else 5)
            if key.startswith("lait_"):
                grams *= 1.03
            return count * grams, "cuillere_convertie_estimee"
        spoon = SPOON_NO_SIZE.match(value)
        if spoon:
            grams = 8 if key == "farine_ble" else 15
            if key.startswith("lait_"):
                grams *= 1.03
            return float(spoon.group(1).replace(",", ".")) * grams, "cuillere_sans_taille_supposee_a_soupe"
        volume = VOLUME.match(value)
        if not volume and re.search(r"\bpot\b", value):
            volume = re.search(rf"\b{NUMBER}\s*(ml|cl|dl|l)\b", value)
        if volume:
            count = float(volume.group(1).replace(",", "."))
            ml = count * {"ml": 1, "cl": 10, "dl": 100, "l": 1000}[volume.group(2)]
            density = 1.03 if key.startswith("lait_") else 0.53 if key == "farine_ble" else 1
            return ml * density, "volume_converti_estime"
        if key == "eau":
            # The amount of plain water does not affect kcal, even when absent.
            return 0, "eau_quantite_inconnue_0_kcal"
        if not COUNT.match(value):
            if key == "farine_ble":
                return 20, "farine_sans_quantite_20g_supposes"
            if key.startswith("lait_"):
                return 257.5, "lait_sans_quantite_250ml_supposes"
            return 100, "creme_sans_quantite_100g_supposes"
        return None, "unite_non_convertie"
    if key == "sel":
        return 5, "sel_sans_quantite_5g_supposes"
    if key == "sel_poivre":
        return 0.3, "sel_0_kcal_poivre_0_3g_suppose"
    if key == "poivre":
        pinch = PINCH.match(value)
        if pinch:
            return float(pinch.group(1).replace(",", ".")) * 0.3, "pincee_0_3g_supposee"
        if not COUNT.match(value):
            return 0.3, "poivre_0_3g_suppose"
        return None, "quantite_poivre_non_convertie"
    if key.startswith("huile_"):
        spoon = SPOON.match(value)
        if spoon:
            qty = float(spoon.group(1).replace(",", "."))
            return qty * (13.5 if spoon.group(2) == "soupe" else 4.5), "cuillere_huile_estimee"
        spoon = SPOON_UNSPECIFIED.match(value)
        if spoon:
            qty = float(spoon.group(1).replace(",", "."))
            return qty * 13.5, "cuillere_sans_taille_supposee_a_soupe"
        volume = VOLUME.match(value)
        if volume:
            qty = float(volume.group(1).replace(",", "."))
            ml = qty * {"ml": 1, "cl": 10, "dl": 100, "l": 1000}[volume.group(2)]
            return ml * 0.9, "volume_huile_estime"
        if DRIZZLE.match(value):
            return 4.5, "filet_huile_1_cuillere_cafe_supposee"
        if not COUNT.match(value):
            return 13.5, "huile_sans_quantite_1_cuillere_soupe_supposee"
        return None, "quantite_huile_non_convertie"
    if key == "ail":
        match = re.match(rf"^\s*{NUMBER}\s+gousses?\b", value)
        if match:
            return float(match.group(1).replace(",", ".")) * 3, "gousse_ail_3g"
        return None, "quantite_ail_non_convertie"
    if key == "echalote":
        spoon = SPOON.match(value)
        if spoon:
            count = float(spoon.group(1).replace(",", "."))
            return count * (10 if spoon.group(2) == "soupe" else 10 / 3), "cuillere_echalote_estimee"
    if key in UNIT_GRAMS:
        match = COUNT.match(value)
        if match:
            # Do not mistake a spoon/box of food for a whole food unit.
            rest = value[match.end():].strip()
            if not re.match(r"^(?:cuillere|boite|sachet|tranche|cl|ml|l|pincee)\b", rest):
                return float(match.group(1).replace(",", ".")) * UNIT_GRAMS[key], "unite_moyenne_estimee"
        if key == "echalote" and not COUNT.match(value):
            return 25, "echalote_sans_quantite_1_unite_supposee"
        if key == "carotte" and not COUNT.match(value):
            return 61, "carotte_sans_quantite_1_unite_supposee"
    return None, "unite_non_convertie"


def estimate_ingredient(label, ciqual):
    expanded = re.sub(r"\b(\d+(?:[.,]\d+)?)\s*(cs|cc)\b",
                      lambda m: m.group(1) + (" cuillères à soupe" if m.group(2).lower() == "cs" else " cuillères à café"),
                      label, flags=re.IGNORECASE)
    if expanded != label:
        item = estimate_ingredient(expanded, ciqual)
        item["ingredient"] = label
        return item
    # Explicitly quantified combined ingredients are additive. Alternatives
    # introduced by "ou" are estimated once, using the first option.
    has_range = bool(re.search(r"\bentre\s+\d+(?:[.,]\d+)?\s*(?:kg|g|gr|grammes?)?\s+et\s+\d", label, flags=re.IGNORECASE))
    parts = [label] if has_range else re.split(r"\s+(?:et|\+)\s+(?=\d+(?:[.,]\d+)?\s*(?:kg|g|gr|grammes?|cuillères?|gousses?)\b)", label, flags=re.IGNORECASE)
    if len(parts) > 1:
        items = [estimate_ingredient(part, ciqual) for part in parts]
        mass = sum(x["masse_g"] for x in items)
        energy = sum(x["kcal"] or 0 for x in items)
        source = ("proxy_generique_faible_confiance" if any(
            x.get("source_estimation") == "proxy_generique_faible_confiance" for x in items)
            else "composants_combines")
        return {"ingredient": label, "statut": "estime" if all(x["statut"] == "estime" for x in items) else "non_resolu", "raison": "composant_non_identifie", "methode": "somme_ingredients_explicites",
                "masse_g": mass, "code_ciqual": "",
                "hypothese_aliment": "ingredients_combines", "source_estimation": source,
                "kcal_100g_utilise": round(100 * energy / mass, 2) if mass else 0, "kcal": round(energy, 2),
                "composants": items}
    alternative = re.split(r"\s+ou\s+", label, maxsplit=1, flags=re.IGNORECASE)
    if len(alternative) == 2:
        item = estimate_ingredient(alternative[0], ciqual)
        item["ingredient"] = label
        item["hypothese_aliment"] += "; premiere_option_supposee"
        return item
    key = food_key(label)
    if key is None:
        return estimate_fallback(label, ciqual)
    grams, method = quantity_grams(label, key)
    if grams is None:
        fallback_key = "poivre" if key == "sel_poivre" else key
        preferred = FoodRule("", FOODS[fallback_key], UNIT_GRAMS.get(fallback_key, 100),
                             DEFAULT_GRAMS.get(fallback_key, UNIT_GRAMS.get(fallback_key, 100)))
        if fallback_key == "ail":
            preferred = FoodRule("", FOODS["ail"], 3, 6)
        elif fallback_key == "poivre":
            preferred = FoodRule("", FOODS["poivre"], 0.3, 0.3, "spice")
        elif fallback_key.startswith("huile_"):
            preferred = FoodRule("", FOODS[fallback_key], 13.5, 13.5, "oil")
        elif fallback_key in {"sucre", "farine_ble", "chapelure"}:
            preferred = FoodRule("", FOODS[fallback_key], 100, DEFAULT_GRAMS.get(fallback_key, 20), "powder")
        elif fallback_key in {"riz_blanc", "pates_seches"}:
            preferred = FoodRule("", FOODS[fallback_key], 100, 100, "grain")
        elif fallback_key in {"champignons", "champignons_paris"}:
            preferred = FoodRule("", FOODS[fallback_key], 20, 200, "mushroom")
        elif fallback_key in {"persil", "basilic", "thym", "thym_seche", "herbes_provence", "laurier"}:
            preferred = FoodRule("", FOODS[fallback_key], 2, DEFAULT_GRAMS[fallback_key], "herb")
        return estimate_fallback(label, ciqual, preferred)
    if key == "sel_poivre":
        key = "poivre"  # salt itself contributes 0 kcal
    code = FOODS[key]
    food = ciqual.get(code)
    if food is None:
        return estimate_fallback(label, ciqual)
    try:
        kcal_100g = float(food["kcal_100g"])
    except ValueError:
        return estimate_fallback(label, ciqual)
    generic_food_assumptions = {
        "farine_ble": "farine_ble_T55_par_defaut",
        "lait_demi_ecreme": "lait_demi_ecreme_par_defaut",
        "creme_fraiche": "creme_epaisse_30pct_par_defaut",
        "thym": "thym_frais_par_defaut",
        "thym_seche": "thym_seche_si_mesure_a_la_cuillere",
        "bouquet_garni": "proxy_thym_frais",
        "vin_blanc": "vin_blanc_sec_sans_perte_cuisson",
        "gruyere_rape": "gruyere_generique",
        "citron": "citron_chair_sans_peau",
        "lardons": "lardons_nature_crus_par_defaut",
        "blanc_poulet": "filet_poulet_sans_peau_cru",
        "parmesan": "parmesan_entier_pour_rape",
        "jambon_cuit": "jambon_cuit_par_defaut",
        "fromage_rape": "melange_fromages_rapes_par_defaut",
        "mozzarella": "mozzarella_lait_vache_par_defaut",
        "champignons": "champignons_de_paris_par_defaut",
        "boeuf_hache": "boeuf_hache_cru_15pct_mg_par_defaut",
        "pates_seches": "pates_seches_crues_par_defaut",
        "creme_liquide": "creme_30pct_fluide_par_defaut",
    }
    assumption = generic_food_assumptions.get(key, "")
    if key == "riz_blanc" and "cru" not in ingredient_query(label):
        assumption = "riz_blanc_cru_par_defaut"
    return {
        "ingredient": label, "statut": "estime", "methode": method,
        "masse_g": round(grams, 2), "code_ciqual": code,
        "hypothese_aliment": assumption,
        "source_estimation": "ciqual_regle_specifique",
        "kcal_100g_utilise": kcal_100g,
        "kcal": round(grams * kcal_100g / 100, 2),
    }


def estimate_recipe(recipe, ciqual):
    details = [estimate_ingredient(label, ciqual) for label in recipe.get("ingredients", [])]
    title = normalize(recipe.get("titre", ""))
    source_ingredients = normalize(" ".join(recipe.get("ingredients", [])))
    missing_main = []
    # These are warnings, not inferred ingredients: titles can be metaphorical
    # and the source must be inspected before adding a quantity.
    for word, aliases in (("thon", r"\bthon\b"), ("saumon", r"\bsaumon\b"),
                          ("poulet", r"\b(?:poulets?|volailles?|ailerons?|escalopes? de poulets?|blancs? de poulets?)\b"),
                          ("boeuf", r"\b(?:boeuf|bifteck|bourguignon|paleron|hampe|bavette)\b"),
                          ("porc", r"\b(?:porc|cochon|lard|jambon)\b")):
        if re.search(rf"\b(?:au|aux|de|du) {word}\b", title) and not re.search(aliases, source_ingredients):
            missing_main.append(word)
    if re.search(r"\b(?:cuisses?|ailes?|ailerons?|rables?|magrets?)\b", title):
        if any(re.fullmatch(r"(?:poulets?|pintades?|canards?|lapins?)(?: entiers?)?", ingredient_query(x))
               for x in recipe.get("ingredients", [])):
            missing_main.append("partie_anatomique_absente_de_la_source")
    # Deep-frying oil is mostly left in the fryer. Estimate absorbed oil from
    # the food mass; retain the listed purchase quantity separately for audit.
    for item in details:
        label = normalize(item["ingredient"])
        if ("huile" in label and re.search(r"\bfriture\b", label)
                and item.get("masse_g", 0) > 100):
            food_mass = sum(x.get("masse_g", 0) for x in details
                            if x is not item and x.get("source_estimation") != "proxy_generique_faible_confiance"
                            and not re.search(r"\b(?:eau|sel|poivre|huile)\b", normalize(x["ingredient"])))
            original = item["masse_g"]
            absorbed = min(original, food_mass * 0.1 if food_mass else 100)
            item["masse_g_indiquee_avant_cuisson"] = original
            item["masse_g"] = round(absorbed, 2)
            item["methode"] = "huile_friture_absorbee_10pct_masse_aliments_hypothese"
            item["hypothese_aliment"] += "; huile_consommee_approximee"
            item["kcal"] = round(absorbed * item["kcal_100g_utilise"] / 100, 2)
    resolved = [item for item in details if item["statut"] == "estime"]
    unresolved = [item for item in details if item["statut"] != "estime"]
    per_person = any("par personne" in normalize(x) for x in recipe.get("ingredients", []))
    complete = bool(details) and not unresolved and not missing_main and not per_person
    total = sum(item["kcal"] or 0 for item in details)
    generic = [item for item in details if item.get("source_estimation") == "proxy_generique_faible_confiance"]
    analogies = [item for item in details if item.get("source_estimation") == "ciqual_proxy_aliment_proche"]
    approximate = [item for item in details if item.get("source_estimation") != "ciqual_regle_specifique"]
    alerts = ["quantite_par_personne_nombre_personnes_inconnu"] if per_person else []
    for item in details:
        label = normalize(item["ingredient"])
        qty = re.match(r"^\s*(\d+(?:[.,]\d+)?)\s+", item["ingredient"])
        if qty and not re.match(r"^\s*\d+(?:[.,]\d+)?\s*(?:kg|g|gr|ml|cl|dl|l)\b", item["ingredient"], re.I):
            count = float(qty.group(1).replace(",", "."))
            grams = item.get("masse_brute_avec_os_g", item.get("masse_g", 0))
            if count > 0 and grams / count > 500 and re.search(r"\b(?:ailes?|cuisses?|escalopes?|aiguillettes?|coeurs?|magrets?)\b", label):
                alerts.append(item["ingredient"] + ": poids par morceau superieur a 500 g")
            if count > 0 and grams / count > 800 and not re.search(r"\b(?:entier|entiere|entiers|entieres|palette|roti|jambon|gigot|poulet|pintade|lapin|canard)\b", label):
                alerts.append(item["ingredient"] + ": masse par unite superieure a 800 g")
        if "masse_brute_possible_avec_os_ou_coquille_a_verifier" in item.get("hypothese_aliment", ""):
            alerts.append(item["ingredient"] + ": rendement comestible a verifier")
        if re.search(r"\bbols? de canards?\b", label):
            alerts.append(item["ingredient"] + ": produit ambigu (viande ou graisse)")
    return {
        "url": recipe.get("url", ""), "titre": recipe.get("titre", ""),
        "ingredients_total": len(details), "ingredients_estimes": len(resolved),
        "statut": "total_estime_source_a_verifier" if complete and missing_main else ("total_estime" if complete else "partiel"),
        "kcal_total_estime": round(total, 1) if complete else "",
        "kcal_sous_total_estime": round(total, 1),
        "qualite_estimation": "source_a_verifier" if missing_main else ("unknown" if unresolved else ("quantite_a_verifier" if alerts else ("faible_proxy_generique" if generic else ("approximative" if approximate else "regles_specifiques")))),
        "alerte_ingredient_titre": " | ".join(missing_main),
        "alertes_quantite": " | ".join(alerts),
        "ingredients_proxy_generique": len(generic),
        "kcal_proxy_generique": round(sum(item["kcal"] for item in generic), 1),
        "ingredients_proxy_proche": len(analogies),
        "kcal_proxy_proche": round(sum(item["kcal"] for item in analogies), 1),
        "ingredients_non_resolus": " | ".join(item["ingredient"] for item in unresolved),
        "details_json": json.dumps(details, ensure_ascii=False),
    }


def run(data_dir, output):
    ciqual = {food["code"]: food for food in read_ciqual(data_dir / "table-ciqual-2025.xlsx")}
    recipes = json.loads((data_dir / "marmiton_plats_1000.json").read_text(encoding="utf-8"))
    rows = [estimate_recipe(recipe, ciqual) for recipe in recipes]
    if output is not None:
        if output.exists():
            raise FileExistsError(f"Refusing to overwrite an existing report: {output}")
        output.parent.mkdir(parents=True, exist_ok=True)
        with output.open("w", encoding="utf-8-sig", newline="") as stream:
            writer = csv.DictWriter(stream, fieldnames=list(rows[0]))
            writer.writeheader()
            writer.writerows(rows)
    reasons = Counter()
    for row in rows:
        for item in json.loads(row["details_json"]):
            if item["statut"] == "non_resolu":
                reasons[item["raison"]] += 1
    return {
        "recipes": len(rows),
        "recipes_with_estimated_total": sum(bool(row["kcal_total_estime"] != "") for row in rows),
        "recipes_with_missing_title_ingredient_warning": sum(bool(row["alerte_ingredient_titre"]) for row in rows),
        "ingredient_occurrences_estimated": sum(row["ingredients_estimes"] for row in rows),
        "ingredient_occurrences_total": sum(row["ingredients_total"] for row in rows),
        "recipes_with_generic_proxy": sum(row["ingredients_proxy_generique"] > 0 for row in rows),
        "generic_proxy_occurrences": sum(row["ingredients_proxy_generique"] for row in rows),
        "unresolved_reasons": dict(reasons.most_common()),
    }


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--data-dir", type=Path, default=Path(__file__).resolve().parents[2] / "Data")
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    print(json.dumps(run(args.data_dir, args.output), ensure_ascii=False, indent=2))
