import 'package:flutter/material.dart';

import '../pages/create_account/create_account_page.dart';
import '../pages/folder/folder_page.dart';
import '../pages/login/login_page.dart';
import '../pages/profile/profile_page.dart';
import '../pages/publish_recipe/publish_recipe_page.dart';
import '../pages/quiz/quiz_page.dart';
import '../pages/recipe_infos/recipe_infos_page.dart';
import '../pages/taste/taste_swipe_page.dart';
import '../pages/user_profile/user_profile_page.dart';
import 'main_tabs_page.dart';

/// Toutes les pages de l'app, par adresse.
final Map<String, WidgetBuilder> appRoutes = {
  '/login': (context) => const LoginPage(),
  '/create_account': (context) => const CreateAccountPage(),
  '/home': (context) => const MainTabsPage(),
  '/profile': (context) => const ProfilePage(),
  '/taste': (context) => const TasteSwipePage(),
  '/publish': (context) => const PublishRecipePage(),
  '/user': (context) {
    final args =
        ModalRoute.of(context)!.settings.arguments as Map<String, dynamic>?;
    return UserProfilePage(userId: args?['id'] as String?);
  },
  '/recipe': (context) {
    final args =
        ModalRoute.of(context)!.settings.arguments as Map<String, dynamic>?;
    return RecipeInfosPage(
      id: args?['id'] as String?,
      description: args?['description'] as String?,
    );
  },
  '/quiz': (context) {
    final args =
        ModalRoute.of(context)!.settings.arguments as Map<String, dynamic>?;
    return QuizPage(
      id: args?['id'] as String?,
      title: args?['title'] as String?,
      description: args?['description'] as String?,
    );
  },
  '/folder': (context) {
    final args =
        ModalRoute.of(context)!.settings.arguments as Map<String, dynamic>?;
    return FolderPage(
      id: args?['id'] as String?,
      label: args?['label'] as String?,
      color: args?['color'] as Color?,
    );
  },
};

/// Pages qu'on peut ouvrir directement depuis l'adresse du navigateur (les
/// autres attendent des arguments).
const directRoutes = {
  '/login',
  '/create_account',
  '/home',
  '/profile',
  '/taste'
};
