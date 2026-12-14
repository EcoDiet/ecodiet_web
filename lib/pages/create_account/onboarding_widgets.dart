import 'package:flutter/material.dart';

import '../../utils/app_style.dart';

/// Cadre des étapes 1 à 5 : contenu défilant, sur toute la largeur.
class OnboardingStepBody extends StatelessWidget {
  const OnboardingStepBody({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.l, AppSpacing.l, AppSpacing.l, AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

/// Question d'une étape, avec une précision facultative dessous.
class OnboardingQuestion extends StatelessWidget {
  const OnboardingQuestion(this.text, {super.key, this.detail});

  final String text;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(text, style: AppTextStyles.sectionTitle),
          ),
          if (detail case final detail?)
            Text(detail, style: AppTextStyles.detail),
        ],
      ),
    );
  }
}
