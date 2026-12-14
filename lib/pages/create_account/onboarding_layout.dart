import 'package:flutter/material.dart';

import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
import '../../widgets/account/branding_panel.dart';
import '../../widgets/app_button.dart';

const onboardingStepTitles = [
  'Créer un compte',
  'Mon profil',
  'Mon objectif',
  'Mon régime',
  'Mes intolérances',
  'Mes goûts',
];

/// Panneau gauche (ordinateur) : logo, accroche et indicateur d'étapes.
class OnboardingBrandingPanel extends StatelessWidget {
  const OnboardingBrandingPanel({
    super.key,
    required this.currentStep,
    required this.onLogoTap,
  });

  final int currentStep;
  final VoidCallback onLogoTap;

  @override
  Widget build(BuildContext context) {
    return BrandingPanel(
      onLogoTap: onLogoTap,
      children: [
        const SizedBox(height: AppSpacing.xxl),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: AppSpacing.s,
          children: [
            for (var i = 0; i < onboardingStepTitles.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOut,
                width: i == currentStep ? 28 : AppSizes.bar,
                height: AppSizes.bar,
                decoration: BoxDecoration(
                  color: i < currentStep
                      ? AppColors.lightGreen
                      : i == currentStep
                          ? AppColors.paleGreen
                          : AppColors.sidebarDivider,
                  borderRadius: AppRadius.bar,
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.m),
        Text(
          _stepCount(currentStep),
          style: AppTextStyles.detail.copyWith(color: AppColors.paleGreen),
        ),
      ],
    );
  }
}

String _stepCount(int step) =>
    'Étape ${step + 1} sur ${onboardingStepTitles.length}';

/// En-tête du téléphone : retour, logo et progression.
class OnboardingMobileHeader extends StatelessWidget {
  const OnboardingMobileHeader({
    super.key,
    required this.currentStep,
    required this.onBack,
    required this.onLogoTap,
  });

  final int currentStep;
  final VoidCallback onBack;
  final VoidCallback onLogoTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                AppBackButton(onPressed: onBack),
                BrandingLogo(
                    asset: 'assets/logo/EcoDiet-Logo.png',
                    height: AppSizes.touchTarget,
                    onTap: onLogoTap),
                // Autant de place qu'à gauche : le logo reste au milieu.
                const SizedBox(width: AppSizes.touchTarget),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.s),
          _Progress(currentStep: currentStep),
        ],
      ),
    );
  }
}

/// En-tête de l'ordinateur : retour, titre de l'étape et progression.
class OnboardingDesktopHeader extends StatelessWidget {
  const OnboardingDesktopHeader({
    super.key,
    required this.currentStep,
    required this.onBack,
  });

  final int currentStep;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xl, bottom: AppSpacing.s),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s),
            child: Row(
              children: [
                AppBackButton(onPressed: onBack),
                const SizedBox(width: AppSpacing.s),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(onboardingStepTitles[currentStep],
                        style: AppTextStyles.largeTitle),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          _Progress(currentStep: currentStep),
        ],
      ),
    );
  }
}

/// Barre de progression et « Étape 2 sur 6 ».
class _Progress extends StatelessWidget {
  const _Progress({required this.currentStep});

  final int currentStep;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          ExcludeSemantics(
            child: ClipRRect(
              borderRadius: AppRadius.bar,
              child: LinearProgressIndicator(
                value: (currentStep + 1) / onboardingStepTitles.length,
                minHeight: AppSizes.bar,
                color: AppColors.green,
                backgroundColor: AppColors.beigeBorder,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(_stepCount(currentStep), style: AppTextStyles.detail),
        ],
      ),
    );
  }
}
