import 'package:flutter/material.dart';

import '../../utils/current_tab.dart';

/// Après la déconnexion : la page de connexion seule, sans rien derrière, et
/// l'onglet Accueil pour la prochaine fois.
///
/// La déconnexion elle-même reste à l'appelant. [navigator] est `null` si la
/// page du bouton s'est fermée pendant l'attente : seul l'onglet change, pour
/// ne pas déranger la personne là où elle est arrivée.
void openLoginAfterLogout(NavigatorState? navigator) {
  currentTab.value = AppTab.home.index;
  navigator?.pushNamedAndRemoveUntil('/login', (_) => false);
}
