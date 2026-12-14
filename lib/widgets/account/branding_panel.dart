import 'package:flutter/material.dart';

import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';

/// Panneau vert à gauche de la connexion, sur ordinateur : logo et accroche.
class BrandingPanel extends StatelessWidget {
  const BrandingPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final text = AppTextStyles.body.copyWith(color: AppColors.paleGreen);
    return ColoredBox(
      color: AppColors.darkGreen,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            children: [
              Image.asset('assets/logo/EcoDiet-Logo-beige.png',
                  height: 200, semanticLabel: 'Logo EcoDiet'),
              const SizedBox(height: AppSpacing.xl),
              Text('Mangez sainement, naturellement.',
                  textAlign: TextAlign.center, style: text),
              const SizedBox(height: AppSpacing.xxl),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.l, vertical: AppSpacing.s),
                decoration: const ShapeDecoration(
                  shape: StadiumBorder(
                      side: BorderSide(color: AppColors.sidebarDivider)),
                ),
                child: Text('Des recettes saines pour la planète',
                    textAlign: TextAlign.center, style: text),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
