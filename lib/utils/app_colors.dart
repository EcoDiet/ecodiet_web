import 'package:flutter/painting.dart';

/// Couleurs de l'app, nommées une fois pour toutes.
///
/// Les teintes qui ne servent qu'à un seul endroit restent écrites dans leur
/// écran.
abstract final class AppColors {
  /// Vert principal : boutons, liens, icônes actives.
  static const green = Color(0xFF2F6B3F);

  /// Vert foncé : barre latérale, en-têtes sombres.
  static const darkGreen = Color(0xFF1F3A24);

  /// Vert très foncé des dégradés.
  static const deepGreen = Color(0xFF24502F);

  /// Vert clair : bordures des champs, accents.
  static const lightGreen = Color(0xFF63A96E);

  /// Vert pâle : textes et icônes sur fond foncé.
  static const paleGreen = Color(0xFF8FBF97);

  /// Fond vert très léger.
  static const greenTint = Color(0xFFE5F0E7);

  /// Séparateurs de la barre latérale.
  static const sidebarDivider = Color(0xFF2F5435);

  /// Fond beige des pages.
  static const beige = Color(0xFFF5ECD9);

  /// Bordure beige.
  static const beigeBorder = Color(0xFFD9CFBB);

  /// Bordure des champs de saisie.
  static const fieldBorder = Color(0xFFB8C9B6);

  /// Trait entre deux lignes d'une même carte.
  static const cardDivider = Color(0xFFEEE8DA);

  /// Fond des pastilles et des barres de choix non choisies.
  static const sand = Color(0xFFF4EFE4);

  /// Texte principal.
  static const text = Color(0xFF1F2E1F);

  /// Texte secondaire.
  static const muted = Color(0xFF5C6B5C);

  /// Texte secondaire, variante légèrement plus chaude.
  static const mutedOlive = Color(0xFF5C6B58);

  /// Orange d'accent : icônes des champs, barre d'application.
  static const orange = Color(0xFFF4A259);

  /// Orange soutenu : onglet actif, favoris.
  static const orangeDark = Color(0xFFEA853D);

  /// Orange de l'accent favoris, un peu assombri pour garder un contraste
  /// ≥ 3:1 sur fond blanc (icônes, WCAG 1.4.11).
  static const heart = Color(0xFFD9692A);

  /// Fond orange léger.
  static const orangeTint = Color(0xFFFDEBDC);

  /// Texte orange foncé sur fond orange léger.
  static const orangeText = Color(0xFF8A4A15);

  /// Gris du « pas pour moi » (contraste 3,5:1 sur blanc).
  static const nope = Color(0xFF8A8A80);

  /// Doré des notes.
  static const gold = Color(0xFFC9A227);

  /// Étoile des notes des membres.
  static const star = Color(0xFFE0A526);

  /// Rouge des erreurs.
  static const error = Color(0xFFC0392B);

  /// Fond rouge léger (allergènes).
  static const redTint = Color(0xFFFCE8E6);

  /// Texte rouge foncé sur fond rouge léger.
  static const redText = Color(0xFF8C2A1E);
}
