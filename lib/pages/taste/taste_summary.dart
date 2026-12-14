import 'package:flutter/material.dart';

import '../../models/taste_profile.dart';
import '../../rules/taste_logic.dart';
import '../../rules/taste_recommendation.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_pill.dart';
import '../../widgets/section_title.dart';

/// Écran de fin du swipe : goûts les plus marqués et action principale.
class TasteSummary extends StatelessWidget {
  final TasteProfile profile;
  final String primaryLabel;
  final VoidCallback? onPrimary;
  final VoidCallback onRestart;

  /// Message sous les goûts (ex. coups de cœur ajoutés aux favoris).
  final String? note;

  /// Ingrédients préférés et leur pourcentage.
  final List<IngredientPreference> ingredients;

  const TasteSummary({
    super.key,
    required this.profile,
    required this.primaryLabel,
    required this.onPrimary,
    required this.onRestart,
    this.note,
    this.ingredients = const [],
  });

  @override
  Widget build(BuildContext context) {
    // Avec les pourcentages par ingrédient, les puces gardent le reste
    // (type de plat, régime, durée, occasions).
    final labels = topTasteLabels(
      ingredients.isEmpty
          ? profile
          : TasteProfile(
              weights: Map.fromEntries(profile.weights.entries
                  .where((e) => !e.key.startsWith('ing:'))),
            ),
      count: 5,
    );

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSizes.dialogWidth),
        child: AppCard(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text('Ton profil gourmand',
                    style: AppTextStyles.largeTitle),
              ),
              Text(
                labels.isEmpty
                    ? 'Rien ne t\'a vraiment tenté : on garde une sélection variée.'
                    : 'On s\'en sert pour trier « Juste pour toi ».',
                style: AppTextStyles.detail,
              ),
              if (labels.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.l),
                Wrap(
                  spacing: AppSpacing.s,
                  runSpacing: AppSpacing.s,
                  children: [for (final l in labels) AppPill(label: l)],
                ),
              ],
              if (ingredients.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.l),
                const SectionTitle('Tes ingrédients préférés'),
                Text('Part des recettes aimées qui en contiennent.',
                    style: AppTextStyles.detail),
                const SizedBox(height: AppSpacing.m),
                for (final p in ingredients) IngredientShareBar(preference: p),
              ],
              if (note case final note?) ...[
                const SizedBox(height: AppSpacing.s),
                Row(
                  children: [
                    const Icon(Icons.favorite_rounded,
                        size: AppSizes.smallIcon, color: AppColors.heart),
                    const SizedBox(width: AppSpacing.s),
                    Expanded(child: Text(note, style: AppTextStyles.body)),
                  ],
                ),
              ],
              const SizedBox(height: AppSpacing.xl),
              AppButton.primary(label: primaryLabel, onPressed: onPrimary),
              const SizedBox(height: AppSpacing.s),
              AppButton.quiet(
                  label: 'Recommencer',
                  icon: Icons.refresh_rounded,
                  onPressed: onRestart),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ingrédient et sa part des recettes aimées, avec une barre dessous.
class IngredientShareBar extends StatelessWidget {
  const IngredientShareBar({super.key, required this.preference});

  final IngredientPreference preference;

  @override
  Widget build(BuildContext context) {
    final p = preference;
    return Semantics(
      label: '${p.label} : ${p.percent} % des recettes aimées',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.m),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(child: Text(p.label, style: AppTextStyles.body)),
                const SizedBox(width: AppSpacing.s),
                Text('${p.percent} %', style: AppTextStyles.label),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            ClipRRect(
              borderRadius: AppRadius.bar,
              child: LinearProgressIndicator(
                value: p.likedShare.clamp(0.0, 1.0),
                minHeight: AppSizes.bar,
                color: AppColors.green,
                backgroundColor: AppColors.sand,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Phrase sur les coups de cœur ajoutés (ou à ajouter) aux favoris.
String? superLikeNote(int count, {required bool pending}) {
  if (count == 0) return null;
  final recipes = count == 1 ? '1 recette' : '$count recettes';
  final plural = count == 1 ? '' : 's';
  return pending
      ? '$recipes coup de cœur ${count == 1 ? 'rejoindra' : 'rejoindront'} '
          'tes favoris à ta première connexion.'
      : '$recipes coup de cœur ajoutée$plural à tes favoris.';
}
