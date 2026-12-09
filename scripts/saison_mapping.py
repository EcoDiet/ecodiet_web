"""Correspondance entre les ingrédients de la base et le calendrier de saison de l'ADEME.

Source : API Impact CO2 de l'ADEME, https://impactco2.fr/api/v1/fruitsetlegumes?month=N
(licence ouverte). Les 12 mois sont fusionnés dans scripts/saison_ademe.json.

Les lignes de DIM_INGREDIENTS sont du texte libre (« 0.5 avocat », « 2 kg d épinards
frais ») : on y cherche le nom d'un produit ADEME par mots-clés, en écartant les produits
transformés (conserve, surgelé, séché, coulis…), dont la saison ne compte pas. Une
alternative (« … ou en boîte », « (surgelé hors saison) ») n'écarte pas la ligne.

Entrée : BDD/DIM/DIM_INGREDIENTS.csv (dossier non versionné).

Sorties (dans BDD/) :
  DIM/DIM_PRODUIT_SAISON.csv     produit_slug, nom, categorie, importe
  FACT/FACT_PRODUIT_MOIS.csv     produit_slug, mois
  FACT/FACT_INGREDIENT_PRODUIT.csv  ingredient_id, produit_slug
et assets/data/saison.json : même contenu, embarqué dans l'app (lib/services/season_calendar.dart).

Usage : python3 scripts/saison_mapping.py
"""

import csv
import json
import re
import unicodedata
from pathlib import Path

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
    r'sauce|seche\w*|secs?|confit\w*|confiture|compote|sirop|huile|vinaigre|'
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
    ('cerise', r'\bcerises?\b'),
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
    ('raisin', r'\braisins?\b'),
    ('coing', r'\bcoings?\b'),
    ('noisette', r'\bnoisettes?\b(?! de beurre)'),
    ('noix', r'\bnoix\b(?! de (muscade|saint|st|beurre|cajou|coco|pecan|macadamia|petoncle))'),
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


def norm(s: str) -> str:
    s = unicodedata.normalize('NFD', s.lower())
    s = ''.join(c for c in s if unicodedata.category(c) != 'Mn')
    s = re.sub(r"[\"'’`]", ' ', s)
    return re.sub(r'\s+', ' ', s).strip()


def cle_app(nom: str) -> str:
    """Clé de l'ingrédient dans saison.json : même calcul que SeasonCalendar.key en Dart."""
    s = nom.replace('’', "'").replace('"', '').lower()
    return re.sub(r'\s+', ' ', s).strip()


def produits(nom: str) -> list[str]:
    raw = nom.lower()
    texte = norm(nom)
    # Seule la partie principale compte : dans « 2 tomates fraîches ou pelées » ou
    # « 4 tomates (en conserve hors saison) », la conserve n'est qu'une alternative.
    principal = re.split(r'\(| ou ', texte, maxsplit=1)[0]
    if TRANSFORME.search(principal):
        return []
    trouves = [slug for slug, motif in MOTIFS if re.search(motif, texte)]
    # « tomates cerise » : la cerise n'est qu'une variété de tomate.
    if 'tomate' in trouves and 'cerise' in trouves:
        trouves.remove('cerise')
    # « maïs » : seulement avec le tréma, pour ne pas confondre avec la conjonction.
    if 'maïs' in raw:
        trouves.append('mais')
    return trouves


def main() -> None:
    ademe = json.loads((SCRIPTS / 'saison_ademe.json').read_text(encoding='utf-8'))
    connus = {p['slug'] for p in ademe}
    assert all(slug in connus for slug, _ in MOTIFS), 'slug absent du calendrier ADEME'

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

    lignes = list(csv.DictReader(open(ROOT / 'DIM' / 'DIM_INGREDIENTS.csv', encoding='utf-8')))
    paires = []
    for row in lignes:
        for slug in produits(row['nom_ingredient']):
            paires.append((int(row['ingredient_id']), slug))
    paires.sort()

    with open(ROOT / 'FACT' / 'FACT_INGREDIENT_PRODUIT.csv', 'w', newline='', encoding='utf-8') as f:
        w = csv.writer(f)
        w.writerow(['ingredient_id', 'produit_slug'])
        w.writerows(paires)

    noms = {row['ingredient_id']: row['nom_ingredient'] for row in lignes}
    app = {
        'source': 'ADEME, Impact CO2 : fruits et légumes de saison (licence ouverte)',
        'produits': {
            p['slug']: {'nom': p['name'], 'mois': p['months'], 'importe': p['slug'] in IMPORTES}
            for p in ademe
        },
        'ingredients': {},
    }
    for ingredient_id, slug in paires:
        app['ingredients'].setdefault(cle_app(noms[str(ingredient_id)]), []).append(slug)
    sortie = ROOT.parent / 'assets' / 'data' / 'saison.json'
    sortie.parent.mkdir(exist_ok=True)
    sortie.write_text(json.dumps(app, ensure_ascii=False, separators=(',', ':')) + '\n',
                      encoding='utf-8')

    print(f'{len(lignes)} ingrédients, {len({i for i, _ in paires})} reliés à un produit, '
          f'{len(paires)} correspondances')


if __name__ == '__main__':
    main()
