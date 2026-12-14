import 'package:flutter/material.dart';

import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';

/// Panneau vert à gauche de la connexion et de l'inscription, sur ordinateur :
/// logo et accroche, puis [children].
class BrandingPanel extends StatelessWidget {
  const BrandingPanel({super.key, this.onLogoTap, this.children = const []});

  /// Voir [BrandingLogo.onTap].
  final VoidCallback? onLogoTap;
  final List<Widget> children;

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
              BrandingLogo(
                  asset: 'assets/logo/EcoDiet-Logo-beige.png',
                  height: 200,
                  onTap: onLogoTap),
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
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}

/// Logo d'EcoDiet ; ramène à la connexion si [onTap] est donné, au doigt comme
/// au clavier.
class BrandingLogo extends StatelessWidget {
  const BrandingLogo(
      {super.key, required this.asset, required this.height, this.onTap});

  final String asset;
  final double height;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final onTap = this.onTap;
    final image = Image.asset(asset,
        height: height,
        semanticLabel: onTap == null
            ? 'Logo EcoDiet'
            : 'Logo EcoDiet - retour à la connexion');
    if (onTap == null) return image;
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
              onTap: onTap, borderRadius: AppRadius.field, child: image),
        ),
      ),
    );
  }
}
