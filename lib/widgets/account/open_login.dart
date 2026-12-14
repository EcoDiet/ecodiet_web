import 'package:flutter/material.dart';

import '../../utils/current_tab.dart';

/// Après la déconnexion : la page de connexion seule, sans rien derrière, et
/// l'onglet Accueil pour la prochaine fois. Le message en cours disparaît.
///
/// La déconnexion elle-même reste à l'appelant. [navigator] est `null` si la
/// page du bouton s'est fermée pendant l'attente : seul l'onglet change, pour
/// ne pas déranger la personne là où elle est arrivée.
void openLoginAfterLogout(NavigatorState? navigator) {
  currentTab.value = AppTab.home.index;
  if (navigator == null) return;
  // « Annuler » agirait sinon sur le compte de la personne suivante.
  ScaffoldMessenger.of(navigator.context).clearSnackBars();
  navigator.pushNamedAndRemoveUntil('/login', (_) => false);
}
