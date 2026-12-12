import 'package:flutter/material.dart';

import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_card.dart';

/// Haut du profil, sur téléphone comme sur ordinateur : un bandeau vert, et
/// par-dessus la carte avec l'initiale, le nom et « Modifier mes infos ».
class ProfileHeader extends StatelessWidget {
  const ProfileHeader({
    super.key,
    required this.avatar,
    required this.name,
    required this.onEdit,
    this.email,
    this.pills = const [],
    this.edgeToEdge = false,
  });

  final String avatar;
  final String name;
  final VoidCallback onEdit;

  /// Sous le nom, s'il y a la place (ordinateur).
  final String? email;
  final List<Widget> pills;

  /// Téléphone : le bandeau touche les bords et passe sous la barre d'état.
  final bool edgeToEdge;

  /// Hauteur du bandeau, et part recouverte par la carte.
  static const double _bandHeight = 120;
  static const double _overlap = 64;

  /// En dessous, le bouton passe sous le nom.
  static const double _wideCard = 560;

  @override
  Widget build(BuildContext context) {
    final bandHeight =
        _bandHeight + (edgeToEdge ? MediaQuery.paddingOf(context).top : 0);
    return Stack(
      children: [
        Container(
          height: bandHeight,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.darkGreen, AppColors.green],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: edgeToEdge
                ? BorderRadius.vertical(bottom: AppRadius.card.bottomLeft)
                : AppRadius.card,
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
              AppSpacing.l, bandHeight - _overlap, AppSpacing.l, 0),
          child: AppCard(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final button = AppButton.secondary(
                  label: 'Modifier mes infos',
                  icon: Icons.edit_outlined,
                  onPressed: onEdit,
                );
                if (constraints.maxWidth >= _wideCard) {
                  return Row(children: [
                    Expanded(child: _identity()),
                    const SizedBox(width: AppSpacing.l),
                    button,
                  ]);
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _identity(),
                    const SizedBox(height: AppSpacing.l),
                    button,
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _identity() {
    return Row(
      children: [
        // L'initiale répète le nom : inutile aux lecteurs d'écran.
        ExcludeSemantics(
          child: CircleAvatar(
            radius: 32,
            backgroundColor: AppColors.green,
            child: Text(avatar,
                style: AppTextStyles.pageTitle.copyWith(color: Colors.white)),
          ),
        ),
        const SizedBox(width: AppSpacing.l),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: AppTextStyles.largeTitle),
              if (email case final email?)
                Text(email, style: AppTextStyles.detail),
              if (pills.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.m),
                Wrap(
                  spacing: AppSpacing.s,
                  runSpacing: AppSpacing.s,
                  children: pills,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
