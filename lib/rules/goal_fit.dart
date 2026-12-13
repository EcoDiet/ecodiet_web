import 'package:flutter/material.dart';

import 'carbon_calculator.dart';
import 'nutrition_calculator.dart';
import '../utils/app_colors.dart';

/// Objectif choisi à l'inscription (colonne `utilisateurs.objectif`).
/// Référence des objectifs : `goalOptions` (inscription) en reprend codes et
/// libellés.
enum UserGoal {
  loseWeight('lose_weight', 'Perdre du poids'),
  maintain('maintain', 'Maintenir mon poids'),
  gainMuscle('gain_muscle', 'Prendre de la masse'),
  eatHealthy('eat_healthy', 'Manger équilibré'),
  reduceCarbon('reduce_carbon', 'Réduire mon empreinte carbone');

  const UserGoal(this.code, this.label);
  final String code;
  final String label;

  static UserGoal? fromCode(String? code) {
    for (final g in values) {
      if (g.code == code) return g;
    }
    return null;
  }
}

/// Objectif de la personne connectée, `null` sans compte ou sans objectif.
/// Chargé par `EcoDietApi.loadGoal()` ; les cartes et la fiche l'écoutent.
final currentGoal = ValueNotifier<UserGoal?>(null);

enum GoalFitLevel {
  good('Très adaptée', AppColors.green),
  fair('Moyennement adaptée', AppColors.gold),
  poor('Peu adaptée', AppColors.orangeDark);

  const GoalFitLevel(this.label, this.color);
  final String label;
  final Color color;
}

/// Une raison du verdict : « Peu calorique : 56 kcal pour 100 g ».
class GoalReason {
  const GoalReason(this.text, {required this.positive});
  final String text;
  final bool positive;
}

/// Verdict d'une recette pour un objectif, avec ses raisons.
class GoalFit {
  const GoalFit(this.goal, this.points, this.reasons);

  final UserGoal goal;

  /// Somme des critères : 2 et plus, très adaptée ; 0 ou 1, moyennement ;
  /// en dessous, peu adaptée.
  final int points;
  final List<GoalReason> reasons;

  GoalFitLevel get level => points >= 2
      ? GoalFitLevel.good
      : points >= 0
          ? GoalFitLevel.fair
          : GoalFitLevel.poor;
}

String _kcal(double v) => '${v.round()} kcal';

/// Juge une recette pour [goal], à partir de ses valeurs nutritionnelles
/// (pour 100 g, et par portion si [portions] est connu), de son impact
/// carbone et de la saison. `null` si les données manquent pour ce jugement.
///
/// Repères simples, pour une indication et pas un conseil médical :
/// densité calorique (kcal pour 100 g), part des calories venant des
/// protéines, fibres (« source de fibres » dès 3 g pour 100 g), score santé,
/// calories et protéines par portion quand on les connaît.
GoalFit? evaluateGoalFit(
  UserGoal goal, {
  RecipeNutrition? nutrition,
  int? portions,
  RecipeCarbon? carbon,
  bool inSeason = false,
}) {
  final reasons = <GoalReason>[];
  var points = 0;
  void add(int p, String text) {
    points += p;
    reasons.add(GoalReason(text, positive: p > 0));
  }

  if (goal == UserGoal.reduceCarbon) {
    if (carbon == null) return null;
    final grade = carbon.grade;
    final p = switch (grade) {
      CarbonGrade.a => 2,
      CarbonGrade.b => 1,
      CarbonGrade.c => 0,
      CarbonGrade.d => -1,
      CarbonGrade.e => -2,
    };
    if (p != 0) {
      add(p, 'Impact carbone ${grade.label.toLowerCase()} (${grade.letter})');
    } else {
      reasons
          .add(const GoalReason('Impact carbone moyen (C)', positive: false));
    }
    if (inSeason) add(1, 'Produits frais de saison');
    return GoalFit(goal, points, reasons);
  }

  if (nutrition == null) return null;
  final f = nutrition.per100g;
  final density = f.kcal;
  final proteinShare = density > 0 ? f.proteins * 4 / density * 100 : 0.0;
  final portion =
      portions != null && portions > 0 ? nutrition.perPortion(portions) : null;
  final grade = nutrition.grade;

  switch (goal) {
    case UserGoal.loseWeight:
      if (density <= 100) {
        add(2, 'Très peu calorique : ${_kcal(density)} pour 100 g');
      } else if (density <= 150) {
        add(1, 'Peu calorique : ${_kcal(density)} pour 100 g');
      } else if (density > 350) {
        add(-2, 'Très calorique : ${_kcal(density)} pour 100 g');
      } else if (density > 250) {
        add(-1, 'Calorique : ${_kcal(density)} pour 100 g');
      }
      if (proteinShare >= 20) {
        add(1, 'Riche en protéines, qui rassasient');
      }
      if (f.fiber >= 3) add(1, 'Source de fibres');
      if (grade == HealthGrade.d || grade == HealthGrade.e) {
        add(-1, 'Score santé ${grade.letter}');
      }
      if (portion != null) {
        if (portion.kcal > 750) {
          add(-1, 'Portion copieuse : ${_kcal(portion.kcal)}');
        } else if (portion.kcal <= 500) {
          add(1, 'Portion légère : ${_kcal(portion.kcal)}');
        }
      }
    case UserGoal.gainMuscle:
      final share = '${proteinShare.round()} % des calories';
      if (proteinShare >= 25) {
        add(2, 'Très riche en protéines : $share');
      } else if (proteinShare >= 18) {
        add(1, 'Riche en protéines : $share');
      } else if (proteinShare < 12) {
        add(-1, 'Peu de protéines : $share');
      }
      if (density >= 150) {
        add(1, 'Énergétique : ${_kcal(density)} pour 100 g');
      } else if (density < 70) {
        add(-1, 'Peu énergétique : ${_kcal(density)} pour 100 g');
      }
      if (portion != null) {
        final g = portion.proteins.round();
        if (g >= 25) {
          add(1, '$g g de protéines par portion');
        } else if (g < 15) {
          add(-1, 'Seulement $g g de protéines par portion');
        }
      }
      if (grade == HealthGrade.e) add(-1, 'Score santé E');
    case UserGoal.maintain:
      if (grade == HealthGrade.a || grade == HealthGrade.b) {
        add(1, 'Score santé ${grade.letter}');
      } else if (grade == HealthGrade.d || grade == HealthGrade.e) {
        add(-1, 'Score santé ${grade.letter}');
      }
      if (proteinShare >= 15) add(1, 'Bonne part de protéines');
      if (density > 350) {
        add(-1, 'Très calorique : ${_kcal(density)} pour 100 g');
      }
      if (portion != null) {
        if (portion.kcal > 900) {
          add(-1, 'Portion très copieuse : ${_kcal(portion.kcal)}');
        } else if (portion.kcal >= 300) {
          add(1, 'Portion raisonnable : ${_kcal(portion.kcal)}');
        }
      }
    case UserGoal.eatHealthy:
      final p = switch (grade) {
        HealthGrade.a => 2,
        HealthGrade.b => 1,
        HealthGrade.c => 0,
        HealthGrade.d => -1,
        HealthGrade.e => -2,
      };
      if (p != 0) {
        add(p, 'Score santé ${grade.letter} (${grade.label.toLowerCase()})');
      }
      if (nutrition.fruitVegPercent >= 40) {
        add(1,
            '${nutrition.fruitVegPercent.round()} % de fruits, légumes et légumineuses');
      }
      if (f.fiber >= 3) add(1, 'Source de fibres');
    case UserGoal.reduceCarbon:
      break; // Traité plus haut.
  }
  return GoalFit(goal, points, reasons);
}
