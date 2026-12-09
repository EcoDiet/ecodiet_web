#!/usr/bin/env python3
"""Exporte le catalogue de recettes de BigQuery en un fichier SQL pour Supabase.

Lit les 14 tables du catalogue (dim_* et fact_*) avec `bq head`, qui ne lance aucune
requête facturée. Vérifie que chaque lien pointe vers une ligne existante, puis écrit
un fichier SQL qui insère les lignes, ou met à jour celles qui existent déjà.

Le fichier ne supprime rien : supprimer une recette effacerait en cascade les favoris,
dossiers et swipes qui la mentionnent. Les comptes (dim_utilisateur) ne sont pas exportés.

Usage :
    python3 scripts/export_catalogue_bigquery.py --out /chemin/hors/du/depot/catalogue.sql
    supabase db query --remote --file /chemin/hors/du/depot/catalogue.sql

Prérequis : `gcloud auth login` avec un compte qui peut lire le dataset.
"""

import argparse
import json
import subprocess
import sys

# (table BigQuery, table Postgres, colonnes, colonnes entières, clé primaire)
TABLES = [
    ("dim_allergene", "dim_allergene", ["allergene_id", "libelle"], {"allergene_id"}, ["allergene_id"]),
    ("dim_equipement", "dim_equipement", ["equipement_id", "nom_equipement"], {"equipement_id"}, ["equipement_id"]),
    ("dim_ingredients", "dim_ingredient", ["ingredient_id", "nom_ingredient"], {"ingredient_id"}, ["ingredient_id"]),
    ("dim_occasion", "dim_occasion", ["occasion_id", "libelle"], {"occasion_id"}, ["occasion_id"]),
    ("dim_regime", "dim_regime", ["regime_id", "libelle"], {"regime_id"}, ["regime_id"]),
    ("dim_temps_bin", "dim_temps_bin", ["temps_bin_id", "libelle", "min_minutes", "max_minutes"],
     {"temps_bin_id", "min_minutes", "max_minutes"}, ["temps_bin_id"]),
    ("dim_type_plat", "dim_type_plat", ["type_plat_id", "libelle"], {"type_plat_id"}, ["type_plat_id"]),
    ("fact_recette_base", "fact_recette_base",
     ["recette_id", "titre", "photo", "etapes", "duree_minute", "temps_bin_id"],
     {"duree_minute", "temps_bin_id"}, ["recette_id"]),
    ("fact_ingredients_recette", "fact_ingredients_recette", ["recette_id", "ingredient_id"], {"ingredient_id"},
     ["recette_id", "ingredient_id"]),
    ("fact_recette_allergene", "fact_recette_allergene", ["recette_id", "allergene_id"], {"allergene_id"},
     ["recette_id", "allergene_id"]),
    ("fact_recette_equipements", "fact_recette_equipement", ["recette_id", "equipement_id"], {"equipement_id"},
     ["recette_id", "equipement_id"]),
    ("fact_recette_occasion", "fact_recette_occasion", ["recette_id", "occasion_id"], {"occasion_id"},
     ["recette_id", "occasion_id"]),
    ("fact_recette_regime", "fact_recette_regime", ["recette_id", "regime_id"], {"regime_id"},
     ["recette_id", "regime_id"]),
    ("fact_recette_type_plat", "fact_recette_type_plat", ["recette_id", "type_plat_id"], {"type_plat_id"},
     ["recette_id", "type_plat_id"]),
]

# Colonnes obligatoires dans Postgres (not null), hors clés primaires.
NOT_NULL = {
    "dim_allergene": ["libelle"], "dim_equipement": ["nom_equipement"], "dim_ingredient": ["nom_ingredient"],
    "dim_occasion": ["libelle"], "dim_regime": ["libelle"], "dim_type_plat": ["libelle"],
    "dim_temps_bin": ["libelle", "min_minutes", "max_minutes"],
    "fact_recette_base": ["titre", "duree_minute"],
}

# Liens à vérifier : (table Postgres, colonne) -> (table référencée, colonne référencée)
FOREIGN_KEYS = {
    ("fact_recette_base", "temps_bin_id"): ("dim_temps_bin", "temps_bin_id"),
    ("fact_ingredients_recette", "ingredient_id"): ("dim_ingredient", "ingredient_id"),
    ("fact_recette_allergene", "allergene_id"): ("dim_allergene", "allergene_id"),
    ("fact_recette_equipement", "equipement_id"): ("dim_equipement", "equipement_id"),
    ("fact_recette_occasion", "occasion_id"): ("dim_occasion", "occasion_id"),
    ("fact_recette_regime", "regime_id"): ("dim_regime", "regime_id"),
    ("fact_recette_type_plat", "type_plat_id"): ("dim_type_plat", "type_plat_id"),
}
for _pg in ("fact_ingredients_recette", "fact_recette_allergene", "fact_recette_equipement",
            "fact_recette_occasion", "fact_recette_regime", "fact_recette_type_plat"):
    FOREIGN_KEYS[(_pg, "recette_id")] = ("fact_recette_base", "recette_id")


def bq_json(args):
    """Lance `bq` et renvoie sa sortie JSON."""
    result = subprocess.run(["bq", *args], capture_output=True, text=True, check=False)
    if result.returncode != 0:
        sys.exit(f"Erreur bq {' '.join(args[:3])}… :\n{result.stderr.strip()[-500:]}")
    return json.loads(result.stdout)


def read_table(project, dataset, table_id):
    """Lit toutes les lignes d'une table, et vérifie qu'on a bien tout reçu."""
    ref = f"{project}:{dataset}.{table_id}"
    expected = int(bq_json([f"--project_id={project}", "--format=json", "show", ref]).get("numRows", 0))
    rows = bq_json([f"--project_id={project}", "--format=json", "head", "-n", str(expected + 10), ref])
    if len(rows) != expected:
        sys.exit(f"{table_id} : {len(rows)} lignes lues au lieu de {expected}.")
    return rows


def convert(row, columns, int_columns):
    out = {}
    for col in columns:
        value = row.get(col)
        if value is None:
            out[col] = None
        elif col in int_columns:
            out[col] = int(float(value))
        else:
            out[col] = str(value).replace("\x00", "")
    return out


def literal(value):
    if value is None:
        return "null"
    if isinstance(value, int):
        return str(value)
    return "'" + value.replace("'", "''") + "'"


def upsert_sql(table, columns, pk, rows):
    if not rows:
        return f"-- {table} : aucune ligne\n"
    values = ",\n".join("  (" + ", ".join(literal(r[c]) for c in columns) + ")" for r in rows)
    updates = [c for c in columns if c not in pk]
    if updates:
        action = "do update set " + ", ".join(f"{c} = excluded.{c}" for c in updates)
    else:
        action = "do nothing"
    return (f"insert into public.{table} ({', '.join(columns)}) values\n{values}\n"
            f"on conflict ({', '.join(pk)}) {action};\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--project", default="hazel-logic-476722-u9")
    parser.add_argument("--dataset", default="dataiku")
    parser.add_argument("--prefix", default="node_7e227912_ECODIETYNOV_")
    parser.add_argument("--out", required=True, help="Fichier SQL à écrire (hors du dépôt)")
    parser.add_argument("--skip-orphans", action="store_true",
                        help="Ignorer les liens vers des lignes absentes au lieu de s'arrêter")
    args = parser.parse_args()

    data = {}
    for bq_name, pg_name, columns, int_columns, _pk in TABLES:
        raw = read_table(args.project, args.dataset, args.prefix + bq_name)
        data[pg_name] = [convert(r, columns, int_columns) for r in raw]

    problems = []
    for bq_name, pg_name, columns, _ints, pk in TABLES:
        keys = [tuple(r[c] for c in pk) for r in data[pg_name]]
        if len(keys) != len(set(keys)):
            problems.append(f"{pg_name} : {len(keys) - len(set(keys))} doublon(s) de clé primaire")
        missing = sum(1 for r in data[pg_name] for c in pk + NOT_NULL.get(pg_name, []) if r[c] is None)
        if missing:
            problems.append(f"{pg_name} : {missing} valeur(s) obligatoire(s) vide(s)")

    orphans = {}
    for (table, col), (ref_table, ref_col) in FOREIGN_KEYS.items():
        known = {r[ref_col] for r in data[ref_table]}
        bad = [r for r in data[table] if r[col] is not None and r[col] not in known]
        if bad:
            orphans[(table, col)] = bad
            problems.append(f"{table}.{col} : {len(bad)} lien(s) vers une ligne absente de {ref_table}")

    for line in problems:
        print("ATTENTION", line)
    blocking = [p for p in problems if "lien(s)" not in p] or (orphans and not args.skip_orphans)
    if blocking:
        sys.exit("Arrêt : corriger les données, ou relancer avec --skip-orphans pour ignorer les liens orphelins.")
    for (table, col), bad in orphans.items():
        ids = {id(r) for r in bad}
        data[table] = [r for r in data[table] if id(r) not in ids]

    with open(args.out, "w", encoding="utf-8") as f:
        f.write("-- Catalogue EcoDiet exporté de BigQuery. Ajoute ou met à jour, ne supprime rien.\n")
        f.write("begin;\n\n")
        for _bq, pg_name, columns, _ints, pk in TABLES:
            f.write(upsert_sql(pg_name, columns, pk, data[pg_name]) + "\n")
        f.write("commit;\n")

    print(f"{'table':28} lignes")
    for _bq, pg_name, *_ in TABLES:
        print(f"{pg_name:28} {len(data[pg_name])}")
    print(f"Fichier écrit : {args.out}")


if __name__ == "__main__":
    main()
