import 'package:flutter/foundation.dart';

/// Onglet affiché par l'écran principal (`MainTabsPage`) : 0 Accueil, 1 Fil,
/// 2 Favoris, 3 Profil. Partagé avec la barre de navigation et la page
/// Profil.
final ValueNotifier<int> currentTab = ValueNotifier<int>(0);
