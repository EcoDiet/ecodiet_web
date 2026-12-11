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

const allergyOptions = [
  AllergyOption(value: 'gluten', label: 'Gluten', emoji: '🌾'),
  AllergyOption(value: 'lactose', label: 'Lactose', emoji: '🥛'),
  AllergyOption(value: 'nuts', label: 'Fruits à coque', emoji: '🌰'),
  AllergyOption(value: 'seafood', label: 'Fruits de mer', emoji: '🦐'),
  AllergyOption(value: 'eggs', label: 'Œufs', emoji: '🥚'),
  AllergyOption(value: 'soy', label: 'Soja', emoji: '🫘'),
  AllergyOption(value: 'peanuts', label: 'Arachides', emoji: '🥜'),
];

const onboardingStepTitles = [
  'Créer un compte',
  'Mon profil',
  'Mon objectif',
  'Mon régime',
  'Mes intolérances',
  'Mes goûts',
];
