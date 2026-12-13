import 'package:flutter/material.dart';

/// Onglets de l'écran principal, dans l'ordre de la barre de navigation : la
/// seule liste à modifier. La page de chacun est dans `MainTabsPage`.
enum AppTab {
  home('Accueil',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home,
      mobileIcon: Icons.home_outlined,
      mobileSelectedIcon: Icons.home_rounded),
  feed('Fil',
      icon: Icons.dynamic_feed_outlined,
      selectedIcon: Icons.dynamic_feed,
      mobileIcon: Icons.dynamic_feed_outlined,
      mobileSelectedIcon: Icons.dynamic_feed_rounded),
  favorites('Favoris',
      icon: Icons.favorite_border,
      selectedIcon: Icons.favorite,
      mobileIcon: Icons.favorite_border_rounded,
      mobileSelectedIcon: Icons.favorite_rounded),
  profile('Profil',
      icon: Icons.person_outline,
      selectedIcon: Icons.person,
      mobileIcon: Icons.person_outline_rounded,
      mobileSelectedIcon: Icons.person_rounded);

  const AppTab(
    this.label, {
    required this.icon,
    required this.selectedIcon,
    required this.mobileIcon,
    required this.mobileSelectedIcon,
  });

  final String label;

  /// Icônes de la barre de gauche (ordinateur).
  final IconData icon;
  final IconData selectedIcon;

  /// Icônes de la barre du bas (téléphone), plus arrondies.
  final IconData mobileIcon;
  final IconData mobileSelectedIcon;
}

/// Onglet affiché par l'écran principal (`MainTabsPage`) : sa position dans
/// [AppTab]. Partagé avec la barre de navigation et la page Profil.
final ValueNotifier<int> currentTab = ValueNotifier<int>(AppTab.home.index);
