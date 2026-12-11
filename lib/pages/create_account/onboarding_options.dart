import 'package:flutter/material.dart';

import '../../services/goal_fit.dart' show UserGoal;

// ── Modèles de données des options ──────────────────────────────────────────

/// Objectif proposé : code et libellé viennent de [UserGoal], la référence.
class GoalOption {
  final UserGoal goal;
  final IconData icon;
  final String sub;
  const GoalOption({
    required this.goal,
    required this.icon,
    required this.sub,
  });

  String get value => goal.code;
  String get label => goal.label;
}

class DietOption {
  final String value;
  final String label;
  final String emoji;
  const DietOption({
    required this.value,
    required this.label,
    required this.emoji,
  });
}

class AllergyOption {
  final String value;
  final String label;
  final String emoji;
  const AllergyOption({
    required this.value,
    required this.label,
    required this.emoji,
  });
}

const goalOptions = [
  GoalOption(
    goal: UserGoal.loseWeight,
    icon: Icons.trending_down,
    sub: 'Atteindre mon poids idéal',
  ),
  GoalOption(
    goal: UserGoal.maintain,
    icon: Icons.balance,
    sub: 'Garder ma forme actuelle',
  ),
  GoalOption(
    goal: UserGoal.gainMuscle,
    icon: Icons.fitness_center,
    sub: 'Développer ma masse musculaire',
  ),
  GoalOption(
    goal: UserGoal.eatHealthy,
    icon: Icons.spa_outlined,
    sub: 'Adopter de meilleures habitudes',
  ),
  GoalOption(
    goal: UserGoal.reduceCarbon,
    icon: Icons.eco_outlined,
    sub: 'Manger local et durable',
  ),
];

const dietOptions = [
  DietOption(value: 'omnivore', label: 'Omnivore', emoji: '🥩'),
  DietOption(value: 'vegetarian', label: 'Végétarien', emoji: '🥦'),
  DietOption(value: 'vegan', label: 'Végan', emoji: '🌱'),
  DietOption(value: 'pescatarian', label: 'Pescétarien', emoji: '🐟'),
  DietOption(value: 'flexitarian', label: 'Flexitarien', emoji: '🥗'),
];

/// Les 13 allergènes de la base. Les premiers gardent leur ancien code
/// (`nuts`…), déjà enregistré dans des profils ; les autres prennent celui de
/// la base.
const allergyOptions = [
  AllergyOption(value: 'gluten', label: 'Gluten', emoji: '🌾'),
  AllergyOption(value: 'lactose', label: 'Lactose', emoji: '🥛'),
  AllergyOption(value: 'eggs', label: 'Œufs', emoji: '🥚'),
  AllergyOption(value: 'peanuts', label: 'Arachides', emoji: '🥜'),
  AllergyOption(value: 'nuts', label: 'Fruits à coque', emoji: '🌰'),
  AllergyOption(value: 'soy', label: 'Soja', emoji: '🫘'),
  AllergyOption(value: 'sesame', label: 'Sésame', emoji: '🥯'),
  AllergyOption(value: 'poisson', label: 'Poisson', emoji: '🐟'),
  AllergyOption(value: 'crustaces', label: 'Crustacés', emoji: '🦐'),
  AllergyOption(value: 'mollusques', label: 'Mollusques', emoji: '🦪'),
  AllergyOption(value: 'celeri', label: 'Céleri', emoji: '🥬'),
  AllergyOption(value: 'moutarde', label: 'Moutarde', emoji: '🌭'),
  AllergyOption(value: 'sulfites', label: 'Sulfites', emoji: '🍷'),
];

/// Codes d'allergie d'un profil, l'ancien choix « Fruits de mer » (`seafood`)
/// remplacé par les deux allergènes qu'il couvrait.
Set<String> allergyCodes(Iterable<String> codes) => {
      for (final code in codes)
        if (code == 'seafood') ...['crustaces', 'mollusques'] else code,
    };

const onboardingStepTitles = [
  'Créer un compte',
  'Mon profil',
  'Mon objectif',
  'Mon régime',
  'Mes intolérances',
  'Mes goûts',
];
