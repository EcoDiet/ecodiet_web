import 'package:flutter/material.dart';

import '../utils/app_colors.dart';
import '../utils/app_style.dart';
import '../utils/responsive.dart';

enum _ButtonKind { primary, secondary, quiet, danger, onDark }

/// Bouton rond avec un texte. Un seul principal par groupe d'actions ; inactif
/// si [onPressed] est `null`.
class AppButton extends StatelessWidget {
  /// Action principale : fond vert.
  const AppButton.primary(
      {super.key, required this.label, required this.onPressed, this.icon})
      : _kind = _ButtonKind.primary;

  /// Autre action : contour vert.
  const AppButton.secondary(
      {super.key, required this.label, required this.onPressed, this.icon})
      : _kind = _ButtonKind.secondary;

  /// Action discrète : texte vert seul (« Annuler », un lien).
  const AppButton.quiet(
      {super.key, required this.label, required this.onPressed, this.icon})
      : _kind = _ButtonKind.quiet;

  /// Action qui détruit : fond rouge.
  const AppButton.danger(
      {super.key, required this.label, required this.onPressed, this.icon})
      : _kind = _ButtonKind.danger;

  /// Action principale posée sur un fond vert foncé : fond beige.
  const AppButton.onDark(
      {super.key, required this.label, required this.onPressed, this.icon})
      : _kind = _ButtonKind.onDark;

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final _ButtonKind _kind;

  @override
  Widget build(BuildContext context) {
    final text = Text(label, textAlign: TextAlign.center);
    final leading = icon == null ? null : Icon(icon);
    return switch (_kind) {
      _ButtonKind.primary => FilledButton.icon(
          onPressed: onPressed,
          style: _style(FilledButton.styleFrom(
              backgroundColor: AppColors.green, foregroundColor: Colors.white)),
          icon: leading,
          label: text,
        ),
      _ButtonKind.danger => FilledButton.icon(
          onPressed: onPressed,
          style: _style(FilledButton.styleFrom(
              backgroundColor: AppColors.error, foregroundColor: Colors.white)),
          icon: leading,
          label: text,
        ),
      _ButtonKind.onDark => FilledButton.icon(
          onPressed: onPressed,
          style: _style(FilledButton.styleFrom(
              backgroundColor: AppColors.beige,
              foregroundColor: AppColors.darkGreen)),
          icon: leading,
          label: text,
        ),
      _ButtonKind.secondary => OutlinedButton.icon(
          onPressed: onPressed,
          style: _style(OutlinedButton.styleFrom(
            foregroundColor: AppColors.green,
            side: BorderSide(
                color:
                    onPressed == null ? AppColors.fieldBorder : AppColors.green,
                width: 1.5),
          )),
          icon: leading,
          label: text,
        ),
      _ButtonKind.quiet => TextButton.icon(
          onPressed: onPressed,
          style: _style(TextButton.styleFrom(foregroundColor: AppColors.green),
              horizontal: 10),
          icon: leading,
          label: text,
        ),
    };
  }

  /// Forme, taille et texte communs à tous les boutons.
  static ButtonStyle _style(ButtonStyle colors, {double horizontal = 20}) =>
      colors.copyWith(
        minimumSize: const WidgetStatePropertyAll(
            Size(AppSizes.touchTarget, AppSizes.touchTarget)),
        padding: WidgetStatePropertyAll(EdgeInsets.symmetric(
            horizontal: horizontal, vertical: AppSpacing.s)),
        shape: const WidgetStatePropertyAll(StadiumBorder()),
        textStyle: WidgetStatePropertyAll(AppTextStyles.bodyStrong),
        iconSize: const WidgetStatePropertyAll(AppSizes.smallIcon),
        // Même hauteur partout : sur ordinateur, Material rétrécit sinon ses
        // boutons.
        visualDensity: VisualDensity.standard,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      );
}

/// Bouton rond réduit à une icône. [tooltip] dit ce qu'il fait, au survol et
/// aux lecteurs d'écran.
class AppIconButton extends StatelessWidget {
  const AppIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color = AppColors.muted,
    this.background,
    this.busy = false,
  });

  /// Action principale : fond vert.
  const AppIconButton.primary({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  })  : color = Colors.white,
        background = AppColors.green,
        busy = false;

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color color;
  final Color? background;

  /// Action en cours : un rond d'attente remplace l'icône, plus rien à toucher.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: busy ? null : onPressed,
      tooltip: tooltip,
      style: IconButton.styleFrom(
        foregroundColor: color,
        // Fixée ici : dans un champ de texte, Flutter la dessinerait noire.
        disabledForegroundColor: color.withValues(alpha: 0.38),
        backgroundColor: background,
        disabledBackgroundColor: background,
        fixedSize: const Size.square(AppSizes.touchTarget),
        minimumSize: const Size.square(AppSizes.touchTarget),
        padding: EdgeInsets.zero,
        iconSize: AppSizes.icon,
        visualDensity: VisualDensity.standard,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: busy
          ? const SizedBox.square(
              dimension: AppSizes.smallIcon,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(icon),
    );
  }
}

/// « Retour » en haut d'une page : avec son texte sur ordinateur, réduit à la
/// flèche sur téléphone.
class AppBackButton extends StatelessWidget {
  const AppBackButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  /// Place à lui laisser dans une `AppBar`.
  static double leadingWidth(BuildContext context) =>
      isDesktop(context) ? 136 : 56;

  @override
  Widget build(BuildContext context) {
    return isDesktop(context)
        ? AppButton.quiet(
            label: 'Retour',
            icon: Icons.arrow_back_rounded,
            onPressed: onPressed)
        : AppIconButton(
            icon: Icons.arrow_back_rounded,
            tooltip: 'Retour',
            color: AppColors.green,
            onPressed: onPressed);
  }
}
