import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

// Réglages du style « Doux », à un seul endroit : textes, arrondis, contours,
// espaces, tailles et ombre. Les couleurs sont dans `app_colors.dart`, les
// pièces qui les appliquent (bouton, carte, ligne…) dans `lib/widgets/`.

/// Les textes de l'app : titres en Montserrat, le reste en Inter.
///
/// Chaque graisse est demandée à `google_fonts`, qui charge le vrai fichier de
/// la police. Un `fontWeight` ajouté après coup ne donnerait qu'un faux gras.
abstract final class AppTextStyles {
  /// Titre d'une page.
  static final pageTitle = _title(28);

  /// Nom d'une personne, titre d'une recette.
  static final largeTitle = _title(22);

  /// Titre d'une partie, d'une fenêtre ou d'un écran vide.
  static final sectionTitle = _title(18);

  /// Texte courant.
  static final body = _text(15, FontWeight.w400);

  /// Texte courant mis en avant : nom d'une ligne ou d'une carte, bouton.
  static final bodyStrong = _text(15, FontWeight.w600);

  /// Message bref en bas de l'écran.
  static final message = _text(14, FontWeight.w400, color: _white);

  /// Détail ou explication, en texte secondaire.
  static final detail = _text(13, FontWeight.w400, color: AppColors.muted);

  /// Libellé d'un champ, texte d'une pastille.
  static final label = _text(13, FontWeight.w600);

  static const _white = Color(0xFFFFFFFF);

  /// Texte au milieu de sa ligne : bien centré dans un bouton ou une pastille.
  static const _centered = TextLeadingDistribution.even;

  static TextStyle _title(double size) => GoogleFonts.montserrat(
        fontSize: size,
        fontWeight: FontWeight.w700,
        height: 1.25,
        letterSpacing: 0,
        color: AppColors.text,
      ).copyWith(leadingDistribution: _centered);

  static TextStyle _text(double size, FontWeight weight,
          {Color color = AppColors.text}) =>
      GoogleFonts.inter(
        fontSize: size,
        fontWeight: weight,
        height: 1.4,
        letterSpacing: 0,
        color: color,
      ).copyWith(leadingDistribution: _centered);
}

/// Arrondis. Les boutons et les pastilles sont ronds (`StadiumBorder`).
abstract final class AppRadius {
  static const card = BorderRadius.all(Radius.circular(18));

  /// Champs, messages brefs et menus.
  static const field = BorderRadius.all(Radius.circular(14));

  /// Barres de part ou de progression.
  static const bar = BorderRadius.all(Radius.circular(4));

  /// Bord d'un panneau qui s'ouvre sur la page (filtres).
  static const sheet = Radius.circular(24);
}

/// Contours des champs de saisie.
abstract final class AppBorders {
  static const field = OutlineInputBorder(
    borderRadius: AppRadius.field,
    borderSide: BorderSide(color: AppColors.fieldBorder),
  );

  /// Champ en cours de saisie.
  static const focusedField = OutlineInputBorder(
    borderRadius: AppRadius.field,
    borderSide: BorderSide(color: AppColors.green, width: 2),
  );

  /// Champ dont la saisie est refusée.
  static const errorField = OutlineInputBorder(
    borderRadius: AppRadius.field,
    borderSide: BorderSide(color: AppColors.error, width: 2),
  );
}

/// Espaces entre les éléments et marges intérieures.
abstract final class AppSpacing {
  static const double xs = 4;
  static const double s = 8;
  static const double m = 12;
  static const double l = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

/// Hauteurs et icônes.
abstract final class AppSizes {
  /// Plus petite zone qu'un doigt touche sans se tromper.
  static const double touchTarget = 44;
  static const double field = 48;
  static const double smallIcon = 18;
  static const double icon = 22;

  /// Hauteur d'une barre de part ou de progression.
  static const double bar = 8;

  /// Icône d'un écran vide.
  static const double largeIcon = 34;

  /// Largeur d'une fenêtre ou d'un message bref sur un grand écran.
  static const double dialogWidth = 460;
}

abstract final class AppShadows {
  /// Ombre douce des cartes.
  static const card = [
    BoxShadow(color: Color(0x0F000000), blurRadius: 10, offset: Offset(0, 2)),
  ];
}
