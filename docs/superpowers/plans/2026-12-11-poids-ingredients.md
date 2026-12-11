# Table de poids des ingrédients : plan de réalisation

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** remplacer les poids par pièce approximatifs par une table CSV sourcée, utilisée pour le CO2 (poids avec os) et les macros (poids sans os), et afficher le CO2 par portion.

**Architecture:** `data/poids_ingredients.csv` est lu par un nouveau module Python, `scripts/poids_ingredients.py`, qui choisit aussi le poids d'une ligne. `scripts/carbone_mapping.py` s'en sert et exporte la table dans `assets/data/carbone.json`. L'app refait le même choix en Dart (`lib/services/ingredient_weight.dart`) ; un fichier de cas commun vérifie que les deux sont d'accord.

**Tech Stack:** Python 3 (bibliothèque standard, `unittest`), Flutter 3.44.0 / Dart 3.12.0.

**Spec:** `docs/superpowers/specs/2026-12-11-poids-ingredients-design.md`

## Global Constraints

- Flutter 3.44.0 : ne pas lancer `flutter upgrade`. `pubspec.lock` et `analysis_options.yaml` ne changent pas.
- Aucune dépendance ajoutée, en Python comme en Dart.
- CO2 : poids brut. Macros : poids net.
- Colonnes du CSV : `ingredient,piece,expressions,poids_brut_g,poids_net_g,source,statut`. Statuts : `source`, `estime`, `a_verifier`.
- Codes Agribalyse et Ciqual inchangés.
- Commentaires, messages et textes d'écran en français, comme le reste du projet.
- `assets/data/carbone.json` n'est jamais modifié à la main : `python3 scripts/carbone_mapping.py`.
- Commits sur `dev-esteban` seulement, sans push.

## Review Focus

1. Poids d'une alternative (« 2 cuisses de poulet ou 500 g de filets ») : ignoré, on garde 2 cuisses. Tâche 2.
2. Poids total entre parenthèses (« 6 cuisses de canard (environ 1 kg) ») : 1 kg, pas 6 kg. Tâche 2.
3. Expression courte dans un nom plus précis (« 10 tomates cerises ») : ne prend pas le poids de « tomate ». Tâche 2.
4. Quantité en fraction ou en lettres (« 1/2 poulet », « une cuisse de dinde ») : fonctionne avec la table. Tâche 2.
5. Viande au poids inconnu parmi des ingrédients connus : aucune estimation, même si 75 % des lignes sont reconnues. Tâches 3 et 4.

## Fichiers

| Fichier | Rôle |
|---|---|
| `data/poids_ingredients.csv` (nouveau) | La table |
| `scripts/poids_ingredients.py` (nouveau) | Lire et vérifier la table, choisir le poids d'une ligne |
| `scripts/test_poids_ingredients.py` (nouveau) | Tests du module |
| `test/fixtures/poids_cas.json` (nouveau) | Cas communs au script et à l'app |
| `scripts/carbone_mapping.py` | Utilise le module, exporte la table |
| `lib/services/ingredient_weight.dart` (nouveau) | Même choix du poids, en Dart |
| `lib/services/carbon_calculator.dart`, `nutrition_calculator.dart` | Utilisent le poids brut / net |
| `lib/pages/recipe_infos/recipe_info_widgets.dart` | Ligne CO2 par portion |

---

### Task 1: la table et sa lecture

**Files:** Create `data/poids_ingredients.csv`, `scripts/poids_ingredients.py`, `scripts/test_poids_ingredients.py`.

**Interfaces — Produces:**
- `Poids = namedtuple('Poids', 'motif longueur brut net entier mesure')` : `motif` est une regex sur texte normalisé, sans ancre ; `longueur` celle de l'expression normalisée ; `entier` vrai si `piece == 'entier'` ; `mesure` vrai si `ingredient == '*'`.
- `lire_table(chemin: Path) -> list[Poids]`, triée par `longueur` décroissante ; `ValueError` citant le numéro de ligne si la table est invalide.

- [ ] **Step 1: écrire les tests**, avec des CSV temporaires :

```python
def test_pluriels_et_accents(self):      # expression « cuisse de lapin »
    self.assertTrue(re.match(poids.motif, 'cuisses de lapins'))
def test_oeuf(self):                     # expression « jaune d'œuf »
    self.assertTrue(re.match(poids.motif, 'jaunes d oeufs'))
def test_expressions_multiples(self):    # « cuillère à café|cac » : deux Poids
    self.assertEqual(len(table), 2)
def test_refus(self):  # un subTest par cas, chacun lève ValueError :
    # net > brut ; poids vide ; poids <= 0 ; source vide ; statut inconnu ; expression en double
```

- [ ] **Step 2:** `python3 -m unittest discover -s scripts -p 'test_poids_ingredients.py'` → FAIL (module absent).
- [ ] **Step 3: écrire `lire_table`.** Normaliser avec `texte_ingredient.norm`. Chaque mot d'au moins 3 lettres accepte un `s` ou `x` final facultatif.
- [ ] **Step 4: remplir le CSV.**
  - Les valeurs « Déjà trouvés » et « À vérifier » de la spec, avec leurs liens ; `cuisse de canard` 300/210 (`a_verifier`, branche kcal).
  - Les mesures de `UNITES`, sauf kg, g, mg, l, dl, cl, ml et `filets?` (sa condition ne s'écrit pas en expression), avec `*`, `estime`, « valeur actuelle de l'app » ; plus `huile d'olive` + `cuillère à café` = 5 et `cuillère à soupe` = 15.
  - Oignon, carotte, tomate, tomate cerise, pomme de terre, courgette, poireau, poivron, citron, échalote, œuf et aubergine, au poids actuel de `REGLES`.
  - Les morceaux « À compléter » de la spec : une recherche par morceau, calibre fournisseur de préférence, milieu de la fourchette. Net : 70 % pour volaille, agneau et morceaux avec os ; 100 % sans os. Sans source : poids de la branche kcal (`git show origin/kcal-pipeline-handoff:scripts/estimate_marmiton_fallback.py`), `a_verifier`.
  - Pas de ligne pour la queue de porc : c'est le cas de test « absent ».
- [ ] **Step 5: ajouter `test_vraie_table`** : `lire_table` accepte le CSV du projet, et `cuisse de lapin` y vaut 225/195. Relancer → PASS.
- [ ] **Step 6:** `git add data scripts && git commit -m "feat(poids): table de correspondances des poids"`.

### Task 2: choisir le poids d'une ligne (Python)

**Files:** Modify `scripts/poids_ingredients.py`, `scripts/carbone_mapping.py`, `scripts/test_poids_ingredients.py`. Create `test/fixtures/poids_cas.json`. Regenerate `assets/data/carbone.json`.

**Interfaces**
- Consumes: `Poids`, `lire_table`.
- Produces:
  - `peser(texte: str, regle: str, piece: float, defaut: float, vrac: float, table: list[Poids]) -> tuple[float, float] | None` : (brut, net), ou `None` si le poids est inconnu. `texte` est la ligne normalisée entière, `regle` le texte reconnu par la règle produit, `piece` son poids (0 si absent).
  - `carbone_mapping.analyser(nom)` renvoie `None` (produit inconnu), `0` (négligeable), `'poids_inconnu'` ou `(code, brut, net)`.
  - `carbone.json` gagne `"poids": [[motif, longueur, brut, net, entier, mesure], …]`, `"morceaux"`, `"animaux"` et `"sans_os"` (motifs), et perd les mesures passées dans le CSV.

- [ ] **Step 1: créer `test/fixtures/poids_cas.json`**, liste de `[ligne, brut, net]`, `null` pour un poids inconnu :

```json
[
  ["4 cuisses de lapin", 900, 780],
  ["1 cuisse de dinde", 1000, 700],
  ["une cuisse de dinde", 1000, 700],
  ["1 cuisse de dinde d'environ 700 g", 700, 490],
  ["2 cuillères à café d'huile d'olive", 10, 10],
  ["12 ailes de poulet", 1260, 900],
  ["450 g de cuisses de poulet", 450, 317.05],
  ["450 g de cuisses de poulet désossées", 450, 450],
  ["1 kg de poulet", 1000, 1000],
  ["400 poitrine de porc", 400, 400],
  ["1 queue de porc", null, null],
  ["6 cuisses de canard (environ 1 kg)", 1000, 700],
  ["2 cuisses de poulet ou 500 g de filets", 440, 310],
  ["2 cuisses de poulet (ou 500 g de filets)", 440, 310],
  ["3 oeufs de 60 g", 180, 180],
  ["4 steaks hachés de 100 g chacun", 400, 400],
  ["10 tomates cerises", 150, 150],
  ["2 carottes", 200, 200]
]
```

Ajouter « 1 poulet de 1,8 à 2 kg » (brut 1900, net 1330) et « 1/2 poulet » (la moitié de la ligne `poulet`, `entier`).

- [ ] **Step 2: écrire `test_cas_communs`**, qui compare `analyser` à chaque cas (tolérance 0,01), puis lancer → FAIL.
- [ ] **Step 3: écrire `peser`** dans cet ordre, qui tranche ce que les cas ne montrent pas :

```text
1. Partie principale : texte avant « ou » ou « ( ». Lire n (nombre, fraction, un/une, demi),
   puis retirer l'adjectif (petite, grosse, belle…), comme masse() aujourd'hui.
2. Unité physique (kg, g, mg, l, dl, cl, ml) : brut = n × unité.
   Si la suite, sans « de »/« d », commence par une expression ni `entier` ni `mesure` :
   net = brut × net/brut de la table. Sinon net = brut.
3. n >= 100 sans unité : brut = net = n grammes.
4. Entrée de la table : la plus longue expression au début du reste. Une entrée qui n'est
   pas une mesure est écartée si son expression est plus courte que `regle`.
5. Poids écrit (kg ou g ; « a à b » = moyenne) dans la partie principale, ou dans la
   parenthèse si elle ne commence pas par « ou » : brut = poids, multiplié par n s'il est
   hors parenthèse ou suivi de chacun, chacune, l'un, l'une ou pièce.
   net = brut × rapport de l'entrée (1 sans entrée).
6. Entrée trouvée : n × brut, n × net (n = 1 sans nombre).
7. Le reste commence par un mot de MORCEAUX absent de `regle`, et contient un mot
   d'ANIMAUX : None.
8. Sinon n × piece, ou defaut (avec nombre) / vrac (sans nombre) : brut = net.
Partout : si le texte contient « désossé » ou « sans os », net = brut.
```

`MORCEAUX` : cuisse, haut de cuisse, pilon, aile, manchon, râble, foie, cœur, gésier, gigot, épaule, côte, côtelette, jarret, souris, joue, langue, queue, rognon, pied, oreille, carré, travers, rôti, pavé, filet. `ANIMAUX` : poulet, dinde, canard, canette, oie, pintade, caille, lapin, agneau, mouton, porc, veau, bœuf, sanglier, chevreuil, biche.

- [ ] **Step 4: brancher `analyser` et `main`.** `PLAFONDS` s'applique au brut et au net. `BDD/attendu_carbone.json` garde `[brut, code]` ; un poids inconnu y vaut `null`. `filets?` reste dans `UNITES`, essayé juste après la table.
- [ ] **Step 5:** `python3 scripts/carbone_mapping.py`, puis les tests Python → PASS.
- [ ] **Step 6: garder l'app compatible dans ce commit.** Ne retirer les mesures de `"unites"` qu'en tâche 3 : `flutter test` doit encore passer ici.
- [ ] **Step 7:** commit `feat(poids): poids brut et net d'une ligne d'ingrédient`.

### Task 3: le même choix dans l'app, pour le CO2

**Files:** Create `lib/services/ingredient_weight.dart`, `test/ingredient_weight_test.dart`. Modify `lib/services/carbon_calculator.dart`, `lib/services/recipe_draft.dart:113-117`, `test/ingredient_rules_parity_test.dart`, `test/carbon_calculator_test.dart`, `scripts/carbone_mapping.py`, `assets/data/carbone.json`.

**Interfaces**
- Consumes: les clés JSON de la tâche 2.
- Produces:
  - `class WeightTable { factory WeightTable.fromJson(Map<String, dynamic> json); ({double gross, double net})? weigh(String text, {required String rule, required double piece, required double fallback, required double bulk}); }`
  - `IngredientImpact(this.code, this.grams, this.co2PerKg, {double? netGrams})` : `grams` est le brut, `netGrams` vaut `grams` par défaut. `byPiece` disparaît.
  - `IngredientImpact.unknownWeight` et `bool get hasUnknownWeight` ; `isNegligible` y est faux.
  - `RecipeCarbon({…, this.totalKg = 0})`, `double? perPortion(int? portions)` (`null` si portions est nul ou <= 0, ou si `totalKg` vaut 0).

- [ ] **Step 1: écrire les tests**

```dart
// ingredient_weight_test.dart : pour chaque cas de test/fixtures/poids_cas.json
expect(impact.grams, closeTo(brut, 0.01));
expect(impact.netGrams, closeTo(net, 0.01)); // ou impact.hasUnknownWeight si null

// carbon_calculator_test.dart
test('viande au poids inconnu : aucune estimation', () {
  expect(calculator.evaluate(
      ['1 queue de porc', '2 carottes', '1 oignon', '1 courgette', '2 navets']), isNull);
});
test('CO2 total et par portion, sur le poids avec os', () {
  final c = calculator.evaluate(['4 cuisses de lapin'])!;
  expect(c.totalKg, closeTo(0.9 * 5.2217, 0.001));
  expect(c.perPortion(4), closeTo(0.9 * 5.2217 / 4, 0.001));
  expect(c.perPortion(null), isNull);
});
```

- [ ] **Step 2:** `flutter test test/ingredient_weight_test.dart test/carbon_calculator_test.dart` → FAIL.
- [ ] **Step 3: écrire `WeightTable.weigh`** selon les 8 étapes de la tâche 2, et l'utiliser dans `analyse`. `evaluate` renvoie `null` dès qu'une ligne a `hasUnknownWeight`. `estimateGrams` n'utilise que les unités physiques et les entrées `mesure`.
- [ ] **Step 4:** `lineStatus` renvoie `LineStatus.unknown` pour un poids inconnu. Le test de parité lit `null` comme « inconnu ou poids inconnu ».
- [ ] **Step 5:** retirer de `UNITES` les mesures passées dans le CSV, relancer `python3 scripts/carbone_mapping.py` et les tests Python.
- [ ] **Step 6:** `flutter analyze` → « No issues found! ». `flutter test` → seuls des tests de `nutrition_calculator_test.dart` sur les poids écrits peuvent échouer ; la tâche 4 les reprend dans le même commit si c'est le cas.
- [ ] **Step 7:** commit `feat(carbone): poids de la table, avec os`.

### Task 4: les macros sur le poids sans os

**Files:** Modify `lib/services/nutrition_calculator.dart`, `test/nutrition_calculator_test.dart`.

**Interfaces — Consumes:** `impact.netGrams`, `impact.hasUnknownWeight`.

- [ ] **Step 1: adapter les tests**

```dart
expect(analyse('1 cuisse de dinde d\'environ 700g')!.grams, closeTo(490, 0.01)); // au lieu de 700
expect(analyse('4 cuisses de lapin')!.grams, closeTo(780, 0.01));
expect(evaluate(['1 queue de porc', '2 carottes', '1 oignon', '1 courgette', '2 navets']), isNull);
```

- [ ] **Step 2:** `flutter test test/nutrition_calculator_test.dart` → FAIL.
- [ ] **Step 3:** `analyse` prend `impact.netGrams` ; supprimer la lecture des poids écrits et `_leadingCount`. `_weightIn` reste pour `unknownMass`. `evaluate` renvoie `null` dès qu'une viande a un poids inconnu.
- [ ] **Step 4:** `flutter test` et `flutter analyze` → tout au vert.
- [ ] **Step 5:** commit `feat(sante): macros sur le poids sans os`.

### Task 5: le CO2 par portion sur la fiche

**Files:** Modify `lib/pages/recipe_infos/recipe_info_widgets.dart`, `lib/pages/recipe_infos_page.dart:566,809`, `test/carbon_calculator_test.dart`.

**Interfaces — Consumes:** `RecipeCarbon.totalKg`, `perPortion`. **Produces:** `CarbonFootprintCard({super.key, this.carbon, this.portions})`, avec `final int? portions`.

- [ ] **Step 1: écrire le test de widget**

```dart
const carbon = RecipeCarbon(intensity: 2.4, coverage: 1, totalKg: 3.4);
// portions: 4    → find.text('Par portion : 850 g CO2e')
// portions: null → find.text('Recette entière : 3,4 kg CO2e')
// totalKg: 0     → aucun des deux textes
// portions: 2    → find.text('Par portion : 1,7 kg CO2e')
```

- [ ] **Step 2:** lancer → FAIL.
- [ ] **Step 3:** ajouter la ligne sous l'en-tête, toujours visible, taille 12, `Colors.grey[700]`. Sous 1 kg : grammes arrondis ; sinon kg avec une décimale et une virgule. Passer `recette?.portions` aux deux endroits de la page.
- [ ] **Step 4:** `flutter test` et `flutter analyze` → tout au vert.
- [ ] **Step 5:** commit `feat(carbone): CO2 par portion sur la fiche recette`.

### Task 6: comparer avant/après et documenter

**Files:** Modify `data/poids_ingredients.csv` (corrections), `assets/data/carbone.json`, `README.md`.

- [ ] **Step 1:** hors du dépôt, comparer l'ancien `analyser` (`git show main:scripts/carbone_mapping.py`) et le nouveau sur les lignes de `git show origin/kcal-pipeline-handoff:data/kcal_handoff/marmiton_plats_1000.json`. Relever les 40 plus gros écarts, le nombre de recettes sans estimation avant/après (avant : 14 sur 1 016) et les lignes à poids inconnu les plus fréquentes.
- [ ] **Step 2:** corriger les écarts anormaux dans le CSV ; si c'est la logique, ajouter d'abord le cas à `poids_cas.json`. Relancer la comparaison.
- [ ] **Step 3:** ajouter au README une section « Poids des ingrédients » : modifier le CSV, lancer `python3 scripts/carbone_mapping.py`, puis les tests Python et `flutter test`.
- [ ] **Step 4:** lancer l'app et regarder une fiche du catalogue : carte carbone et macros.
- [ ] **Step 5:** tests Python, `flutter test`, `flutter analyze` → tout au vert. Commit `docs(poids): comparaison et mode d'emploi de la table`.
