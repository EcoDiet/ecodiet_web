/// Vitamines et minéraux d'une recette : valeurs de référence et repères.
///
/// Les valeurs nutritionnelles de référence (VNR) sont celles d'un adulte,
/// fixées par le règlement européen n° 1169/2011 (annexe XIII). Ce sont elles
/// qu'on lit sur les emballages (« 15 % des VNR »).
enum Micronutrient {
  vitamineA('vitamine A', 'µg', 800, 'vision, peau'),
  vitamineB1('vitamine B1', 'mg', 1.1, 'énergie, nerfs'),
  vitamineB2('vitamine B2', 'mg', 1.4, 'énergie, peau'),
  vitamineB3('vitamine B3', 'mg', 16, 'énergie, peau'),
  vitamineB6('vitamine B6', 'mg', 1.4, 'protéines, nerfs'),
  vitamineB9('vitamine B9', 'µg', 200, 'folates : renouvellement des cellules'),
  vitamineB12('vitamine B12', 'µg', 2.5, 'globules rouges, nerfs'),
  vitamineC('vitamine C', 'mg', 80, 'défenses, absorption du fer'),
  vitamineD('vitamine D', 'µg', 5, 'os, absorption du calcium'),
  vitamineK('vitamine K', 'µg', 75, 'coagulation du sang'),
  calcium('calcium', 'mg', 800, 'os et dents'),
  fer('fer', 'mg', 14, "transport de l'oxygène"),
  magnesium('magnésium', 'mg', 375, 'muscles, nerfs'),
  phosphore('phosphore', 'mg', 700, 'os, énergie'),
  potassium('potassium', 'mg', 2000, 'muscles, tension'),
  zinc('zinc', 'mg', 10, 'défenses, peau'),
  cuivre('cuivre', 'mg', 1, 'utilisation du fer'),
  iode('iode', 'µg', 150, 'thyroïde'),
  selenium('sélénium', 'µg', 55, 'protection des cellules');

  const Micronutrient(this.label, this.unit, this.reference, this.role);

  /// En minuscules, pour s'insérer dans une phrase (« riche en fer »).
  final String label;

  /// mg ou µg, l'unité de [reference] et des valeurs de nutrition.json.
  final String unit;

  /// Valeur nutritionnelle de référence (VNR) d'un adulte, par jour.
  final double reference;

  /// À quoi il sert, en quelques mots.
  final String role;

  /// Part de la VNR apportée par [amount], en %.
  double percentOf(double amount) => amount / reference * 100;

  /// « Vitamine C », pour un titre de ligne.
  String get title => label[0].toUpperCase() + label.substring(1);

  /// Clé dans assets/data/nutrition.json.
  static Micronutrient? fromKey(String key) {
    for (final n in values) {
      if (n.name == key) return n;
    }
    return null;
  }
}

/// Repère européen (règlement n° 1924/2006) : un aliment est « source de »
/// une vitamine ou un minéral s'il apporte au moins 15 % de sa VNR pour 100 g,
/// « riche en » à partir du double, 30 %.
enum MicronutrientLevel {
  source(15),
  rich(30);

  const MicronutrientLevel(this.minPercent);
  final double minPercent;

  static MicronutrientLevel? of(Micronutrient n, double per100g) {
    final percent = n.percentOf(per100g);
    if (percent >= rich.minPercent) return rich;
    if (percent >= source.minPercent) return source;
    return null;
  }
}

/// Un apport notable d'une recette : « Riche en fer », « Source d'iode ».
class MicronutrientHighlight {
  const MicronutrientHighlight(this.nutrient, this.level, this.percent);

  final Micronutrient nutrient;
  final MicronutrientLevel level;

  /// Part de la VNR pour 100 g, en %.
  final double percent;

  String get text {
    final name = nutrient.label;
    if (level == MicronutrientLevel.rich) return 'Riche en $name';
    return RegExp('^[aeiouyéèêh]').hasMatch(name)
        ? "Source d'$name"
        : 'Source de $name';
  }
}

/// Apports notables pour 100 g, les « riche en » d'abord, puis du plus fort
/// au plus faible.
List<MicronutrientHighlight> micronutrientHighlights(
    Map<Micronutrient, double> per100g) {
  final list = [
    for (final e in per100g.entries)
      if (MicronutrientLevel.of(e.key, e.value) case final level?)
        MicronutrientHighlight(e.key, level, e.key.percentOf(e.value)),
  ];
  list.sort((a, b) => a.level != b.level
      ? b.level.index.compareTo(a.level.index)
      : b.percent.compareTo(a.percent));
  return list;
}
