import 'package:eco_diet_v0/utils/current_tab.dart';
import 'package:eco_diet_v0/widgets/account/open_login.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Les deux boutons « Déconnexion » s'en servent : `app_navigation_test.dart`
// (barre verte) et `profile_controller_test.dart` (profil).

void main() {
  testWidgets('après la déconnexion : la connexion seule, onglet Accueil',
      (tester) async {
    currentTab.value = AppTab.profile.index;
    addTearDown(() => currentTab.value = AppTab.home.index);
    await tester.pumpWidget(MaterialApp(
      home: const Text('accueil'),
      routes: {
        '/recipe': (_) => const Text('recette'),
        '/login': (_) => const Text('connexion'),
      },
    ));
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator
      ..pushNamed('/recipe')
      ..pushNamed('/recipe');
    await tester.pumpAndSettle();

    openLoginAfterLogout(navigator);
    await tester.pumpAndSettle();
    expect(find.text('connexion'), findsOneWidget);
    expect(navigator.canPop(), isFalse);
    expect(find.text('recette', skipOffstage: false), findsNothing);
    expect(find.text('accueil', skipOffstage: false), findsNothing);
    expect(currentTab.value, AppTab.home.index);
  });
}
