import 'package:flutter/material.dart';

import '../../utils/app_colors.dart';

const onboardingStepTitles = [
  'Créer un compte',
  'Mon profil',
  'Mon objectif',
  'Mon régime',
  'Mes intolérances',
  'Mes goûts',
];

/// Panneau gauche (desktop) : logo, accroche et indicateur d'étapes.
class OnboardingBrandingPanel extends StatelessWidget {
  final int currentStep;
  final VoidCallback onLogoTap;

  const OnboardingBrandingPanel({
    super.key,
    required this.currentStep,
    required this.onLogoTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.darkGreen,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          GestureDetector(
            onTap: onLogoTap,
            child: Image.asset('assets/logo/EcoDiet-Logo-beige.png',
                height: 200, semanticLabel: 'Logo EcoDiet'),
          ),
          const SizedBox(height: 20),
          const Text(
            'Mangez sainement, naturellement.',
            style: TextStyle(color: AppColors.paleGreen, fontSize: 16),
          ),
          const SizedBox(height: 48),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.sidebarDivider),
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Text(
              'Des recettes saines pour la planète',
              style: TextStyle(color: AppColors.paleGreen, fontSize: 13),
            ),
          ),
          const SizedBox(height: 48),
          // Indicateur d'étapes animé
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(onboardingStepTitles.length, (i) {
              final isActive = i == currentStep;
              final isDone = i < currentStep;
              return Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeInOut,
                    width: isActive ? 28 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: isDone
                          ? AppColors.lightGreen
                          : isActive
                              ? AppColors.paleGreen
                              : AppColors.sidebarDivider,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  if (i < onboardingStepTitles.length - 1)
                    const SizedBox(width: 6),
                ],
              );
            }),
          ),
          const SizedBox(height: 12),
          Text(
            'Étape ${currentStep + 1} sur ${onboardingStepTitles.length}',
            style: const TextStyle(
              color: AppColors.paleGreen,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

/// En-tête du téléphone : retour, logo et progression.
class OnboardingMobileHeader extends StatelessWidget {
  final int currentStep;
  final VoidCallback onBack;
  final VoidCallback onLogoTap;

  const OnboardingMobileHeader({
    super.key,
    required this.currentStep,
    required this.onBack,
    required this.onLogoTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.beige,
      padding: const EdgeInsets.fromLTRB(4, 8, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _BackButton(onPressed: onBack),
              Expanded(
                child: GestureDetector(
                  onTap: onLogoTap,
                  child: Image.asset(
                    'assets/logo/EcoDiet-Logo.png',
                    height: 36,
                    semanticLabel: 'Logo EcoDiet - retour à la connexion',
                  ),
                ),
              ),
              const SizedBox(width: 48),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _ProgressBar(currentStep: currentStep, height: 7),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: _StepCount(currentStep: currentStep),
          ),
        ],
      ),
    );
  }
}

/// En-tête de l'ordinateur : retour, titre de l'étape et progression.
class OnboardingDesktopHeader extends StatelessWidget {
  final int currentStep;
  final VoidCallback onBack;

  const OnboardingDesktopHeader({
    super.key,
    required this.currentStep,
    required this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 32, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _BackButton(onPressed: onBack),
              Expanded(
                child: Text(
                  onboardingStepTitles[currentStep],
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: AppColors.text,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(width: 48),
            ],
          ),
          const SizedBox(height: 16),
          _ProgressBar(currentStep: currentStep, height: 8),
          const SizedBox(height: 4),
          _StepCount(currentStep: currentStep),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  final VoidCallback onPressed;

  const _BackButton({required this.onPressed});

  @override
  Widget build(BuildContext context) => IconButton(
        icon: const Icon(Icons.arrow_back_ios, color: AppColors.text, size: 18),
        onPressed: onPressed,
      );
}

class _ProgressBar extends StatelessWidget {
  final int currentStep;
  final double height;

  const _ProgressBar({required this.currentStep, required this.height});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: LinearProgressIndicator(
        value: (currentStep + 1) / onboardingStepTitles.length,
        backgroundColor: Colors.grey[200],
        valueColor: const AlwaysStoppedAnimation<Color>(AppColors.green),
        minHeight: height,
      ),
    );
  }
}

class _StepCount extends StatelessWidget {
  final int currentStep;

  const _StepCount({required this.currentStep});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: Text(
        'Étape ${currentStep + 1} sur ${onboardingStepTitles.length}',
        style: TextStyle(fontSize: 11, color: Colors.grey[700]),
      ),
    );
  }
}
