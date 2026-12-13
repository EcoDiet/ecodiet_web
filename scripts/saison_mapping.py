"""Correspondance entre les ingrédients de la base et le calendrier de saison de l'ADEME.

Source : API Impact CO2 de l'ADEME, https://impactco2.fr/api/v1/fruitsetlegumes?month=N
(licence ouverte). Les 12 mois sont fusionnés dans scripts/saison_ademe.json.

Les lignes d'ingrédients sont du texte libre (« 0.5 avocat », « 2 kg d épinards
frais ») : on y cherche le nom d'un produit ADEME par mots-clés, en écartant les produits
transformés (conserve, surgelé, séché, coulis…), dont la saison ne compte pas. Une
alternative (« … ou en boîte », « (surgelé hors saison) ») n'écarte pas la ligne.

Sortie principale : assets/data/saison.json, embarqué dans l'app. Il contient le
calendrier et les règles (pas une liste de lignes déjà classées) : l'app classe
elle-même chaque ligne au chargement (lib/rules/season_calendar.dart), y compris
celles des recettes ajoutées après coup.

Si BDD/DIM/DIM_INGREDIENTS.csv (non versionné) est présent, le script classe aussi la
base actuelle et écrit dans BDD/ :
  DIM/DIM_PRODUIT_SAISON.csv, FACT/FACT_PRODUIT_MOIS.csv, FACT/FACT_INGREDIENT_PRODUIT.csv
  attendu_saison.json : résultat attendu par ligne, comparé à l'app par
                        test/rules/ingredient_rules_parity_test.dart

Usage : python3 scripts/saison_mapping.py
"""

import csv
import json
import re
from pathlib import Path

from texte_ingredient import norm, principal

SCRIPTS = Path(__file__).resolve().parent
ROOT = SCRIPTS.parent / 'BDD'

# Produits tropicaux que l'ADEME donne disponibles toute l'année : ils sont importés,
# donc jamais « de saison » en France.
IMPORTES = {
    'ananas', 'avocat', 'banane', 'carambole', 'datte', 'fruitdelapassion',
    'mangue', 'manguebateau', 'noixdecoco',
}

# Mots qui signalent un produit transformé : la ligne entière est écartée.
TRANSFORME = re.compile(
    r'\b(boites?|conserves?|surgele\w*|congele\w*|concentre|coulis|puree|tomates? pelees?|'
    r'sauce|seche\w*|secs?|confit\w*|confiture|compote|sirop|vinaigre|a l (ail|oignon)|'
    r'sel d|sel de|'
    r'poudre|moulue?s?|farine|fecule|semoule|pulpe|boursin|a la tomates?|lait de coco|creme de|'
    r'jus d orange|graines?)\b'
)

# slug ADEME -> motifs (sur le texte normalisé). Les plus précis passent en premier.
MOTIFS = [
    ('choudebruxelles', r'\bchoux? de bruxelles\b'),
    ('choufleur', r'\bchoux?[ -]fleurs?\b'),
    ('noixdecoco', r'\bnoix de coco\b'),
    ('chou', r'\bchoux?\b(?![ -]fleur| de bruxelles)'),
    ('pomme', r'\bpommes?\b(?! de terre)'),
    ('orange', r'\boranges?\b'),
    ('citron', r'\bcitrons?\b(?! vert)'),
    ('clementine', r'\bclementines?\b'),
    ('mandarine', r'\bmandarines?\b'),
    ('kiwi', r'\bkiwis?\b'),
    ('poire', r'\bpoires?\b'),
    ('ananas', r'\bananas\b'),
    ('banane', r'\bbananes?\b'),
    ('avocat', r'\bavocats?\b'),
    ('carambole', r'\bcaramboles?\b'),
    ('datte', r'\bdattes?\b'),
    ('mangue', r'\bmangues?\b'),
    # « tomates cerise » : la cerise n'est qu'une variété de tomate.
    ('cerise', r'(?<!tomate )(?<!tomates )\bcerises?\b'),
    ('fruitdelapassion', r'\bfruits? de la passion\b'),
    ('grenade', r'\bgrenades?\b'),
    ('kaki', r'\bkakis?\b'),
    ('pamplemousse', r'\bpamplemousses?\b'),
    ('rhubarbe', r'\brhubarbes?\b'),
    ('fraise', r'\bfraises?\b'),
    ('cassis', r'\bcassis\b'),
    ('groseille', r'\bgroseilles?\b'),
    ('melon', r'\bmelons?\b'),
    ('peche', r'\bpeches?\b'),
    ('abricot', r'\babricots?\b'),
    ('framboise', r'\bframboises?\b'),
    ('pasteque', r'\bpasteques?\b'),
    ('figue', r'\bfigues?\b'),
    ('myrtille', r'\bmyrtilles?\b'),
    ('prune', r'\bprunes?\b'),
    ('nectarine', r'\bnectarines?\b'),
    ('reineclaude', r'\breines?[ -]claudes?\b'),
    ('raisin', r'(?<!pepin de )(?<!pepins de )\braisins?\b'),
    ('coing', r'\bcoings?\b'),
    # « huile de noix » : l'huile n'est pas le fruit.
    ('noisette', r'(?<!huile de )\bnoisettes?\b(?! de beurre)'),
    ('noix', r'(?<!huile de )\bnoix\b(?! de (muscade|saint|st|beurre|cajou|coco|pecan|macadamia|petoncle))'),
    ('chataigne', r'\bchataignes?\b'),
    ('ail', r'\bail\b'),
    ('betterave', r'\bbetteraves?\b'),
    ('carotte', r'\bcarottes?\b'),
    ('celeri', r'\bceleris?\b'),
    ('courge', r'\b(courges?|butternut)\b'),
    ('potiron', r'\b(potirons?|potimarrons?)\b'),
    ('cresson', r'\bcresson\b'),
    ('endive', r'\bendives?\b'),
    ('epinard', r'\bepinards?\b'),
    ('mache', r'\bmache\b'),
    ('navet', r'\bnavets?\b'),
    ('oignon', r'\boignons?\b'),
    ('panais', r'\bpanais\b'),
    ('poireau', r'\bpoireaux?\b'),
    ('salsifis', r'\bsalsifis\b'),
    ('radis', r'\bradis\b'),
    ('asperge', r'\basperges?\b'),
    ('fenouil', r'\bfenouils?\b'),
    ('artichaut', r'\bartichauts?\b'),
    ('concombre', r'\bconcombres?\b'),
    ('courgette', r'\bcourgettes?\b'),
    ('laitue', r'\b(laitues?|salade verte|salade)\b(?! de fruits)'),
    ('petitpois', r'\bpetits? pois\b'),
    ('blette', r'\b(blettes?|bettes?)\b'),
    ('haricotvert', r'\bharicots? verts?\b'),
    ('poivron', r'\bpoivrons?\b'),
    ('aubergine', r'\baubergines?\b'),
    ('tomate', r'\btomates?\b'),
    ('brocoli', r'\bbrocolis?\b'),
    ('echalote', r'\bechalotes?\b'),
    ('topinambour', r'\btopinambours?\b'),
    ('champignonmorille', r'\bmorilles?\b'),
]


# Règles appliquées au texte en minuscules mais avec ses accents : « maïs » avec le
# tréma, pour ne pas confondre avec la conjonction « mais ».
MOTIFS_BRUTS = [('mais', r'(?<!huile de )\bmaïs\b')]


def produits(nom: str) -> list[str]:
    texte = norm(nom)
    # Seule la partie principale compte : dans « 2 tomates fraîches ou pelées » ou
    # « 4 tomates (en conserve hors saison) », la conserve n'est qu'une alternative.
    if TRANSFORME.search(principal(texte)):
        return []
    brut = nom.lower()
    return ([slug for slug, motif in MOTIFS if re.search(motif, texte)]
            + [slug for slug, motif in MOTIFS_BRUTS if re.search(motif, brut)])


def main() -> None:
    ademe = json.loads((SCRIPTS / 'saison_ademe.json').read_text(encoding='utf-8'))
    connus = {p['slug'] for p in ademe}
    assert all(slug in connus for slug, _ in MOTIFS + MOTIFS_BRUTS), 'slug absent du calendrier ADEME'

    app = {
        'source': 'ADEME, Impact CO2 : fruits et légumes de saison (licence ouverte)',
        'produits': {
            p['slug']: {'nom': p['name'], 'mois': p['months'], 'importe': p['slug'] in IMPORTES}
            for p in ademe
        },
        'transforme': TRANSFORME.pattern,
        'regles': [[slug, motif] for slug, motif in MOTIFS],
        'regles_brutes': [[slug, motif] for slug, motif in MOTIFS_BRUTS],
    }
    sortie = ROOT.parent / 'assets' / 'data' / 'saison.json'
    sortie.parent.mkdir(exist_ok=True)
    sortie.write_text(json.dumps(app, ensure_ascii=False, indent=1) + '\n', encoding='utf-8')
    print(f'{sortie.relative_to(ROOT.parent)} : {len(MOTIFS) + len(MOTIFS_BRUTS)} règles, '
          f'{len(ademe)} produits')

    source = ROOT / 'DIM' / 'DIM_INGREDIENTS.csv'
    if not source.exists():
        print('BDD/ absent : base actuelle non classée')
        return

    with open(ROOT / 'DIM' / 'DIM_PRODUIT_SAISON.csv', 'w', newline='', encoding='utf-8') as f:
        w = csv.writer(f)
        w.writerow(['produit_slug', 'nom', 'categorie', 'importe'])
        for p in ademe:
            w.writerow([p['slug'], p['name'], p['category'], p['slug'] in IMPORTES])

    with open(ROOT / 'FACT' / 'FACT_PRODUIT_MOIS.csv', 'w', newline='', encoding='utf-8') as f:
        w = csv.writer(f)
        w.writerow(['produit_slug', 'mois'])
        for p in ademe:
            for m in p['months']:
                w.writerow([p['slug'], m])

    lignes = list(csv.DictReader(open(source, encoding='utf-8')))
    attendu, paires = {}, []
    for row in lignes:
        trouves = produits(row['nom_ingredient'])
        attendu[row['nom_ingredient']] = trouves
        paires += [(int(row['ingredient_id']), slug) for slug in trouves]
    paires.sort()

    with open(ROOT / 'FACT' / 'FACT_INGREDIENT_PRODUIT.csv', 'w', newline='', encoding='utf-8') as f:
        w = csv.writer(f)
        w.writerow(['ingredient_id', 'produit_slug'])
        w.writerows(paires)
    (ROOT / 'attendu_saison.json').write_text(
        json.dumps(attendu, ensure_ascii=False, indent=0) + '\n', encoding='utf-8')

    print(f'base actuelle : {len(lignes)} ingrédients, {len({i for i, _ in paires})} reliés à '
          f'un produit, {len(paires)} correspondances')


if __name__ == '__main__':
    main()
