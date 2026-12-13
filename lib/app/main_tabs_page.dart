import 'package:flutter/material.dart';

import '../pages/feed/feed_page.dart';
import '../pages/folder/folder_controller.dart' show favoritesFolderId;
import '../pages/folder/folder_page.dart';
import '../pages/home/home_page.dart';
import '../pages/profile/profile_page.dart';
import '../utils/app_colors.dart';
import '../utils/current_tab.dart';

/// Écran principal : la page de l'onglet choisi (Accueil, Fil, Favoris ou
/// Profil).
class MainTabsPage extends StatefulWidget {
  const MainTabsPage({super.key});

  @override
  State<MainTabsPage> createState() => _MainTabsPageState();
}

class _MainTabsPageState extends State<MainTabsPage> {
  /// Onglet affiché, partagé avec la barre compacte des autres pages.
  AppTab get selectedTab => AppTab.values[currentTab.value];

  @override
  void initState() {
    super.initState();
    currentTab.addListener(_onTabChanged);
  }

  @override
  void dispose() {
    currentTab.removeListener(_onTabChanged);
    super.dispose();
  }

  void _onTabChanged() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final Widget page = switch (selectedTab) {
      AppTab.home => const HomePage(),
      AppTab.feed => const FeedPage(),
      AppTab.favorites => const FolderPage(
          id: favoritesFolderId,
          label: 'Favoris',
          color: AppColors.orangeDark,
          showBackButton: false,
        ),
      AppTab.profile => const ProfilePage(),
    };

    // La barre de navigation (à gauche sur ordinateur, en bas sur téléphone)
    // est dans le cadre de l'app (AppFrame) : fixe d'une page à l'autre.
    return Scaffold(body: page);
  }
}
