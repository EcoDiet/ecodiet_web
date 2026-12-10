import 'package:flutter/material.dart';

import '../services/ecodiet_api.dart';
import '../utils/responsive.dart';

const _sidebarColor = Color(0xFF1F3A24);
const _dividerColor = Color(0xFF2F5435);
const _beige = Color(0xFFF5ECD9);

/// Onglet affiché par l'écran principal (`MyHomePage`) : 0 Accueil, 1 Fil,
/// 2 Favoris, 3 Profil. Partagé pour que la barre compacte des autres pages
/// puisse ramener sur un onglet.
final ValueNotifier<int> currentTab = ValueNotifier<int>(0);

/// Un onglet de la navigation principale.
class AppTab {
  const AppTab(this.icon, this.selectedIcon, this.label);

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

/// Mêmes icônes que la grande barre de l'écran principal.
const appTabs = [
  AppTab(Icons.home_outlined, Icons.home, 'Accueil'),
  AppTab(Icons.dynamic_feed_outlined, Icons.dynamic_feed, 'Fil'),
  AppTab(Icons.favorite_border, Icons.favorite, 'Favoris'),
  AppTab(Icons.person_outline, Icons.person, 'Profil'),
];

/// Revient à l'écran principal sur l'onglet [index] en fermant les pages
/// ouvertes par-dessus (recette, profil d'un membre…). Si la page a été
/// ouverte directement depuis l'adresse, l'écran principal la remplace.
void goToTab(BuildContext context, int index) {
  currentTab.value = index;
  final navigator = Navigator.of(context);
  var homeFound = false;
  navigator.popUntil((route) {
    if (route.settings.name == '/home') homeFound = true;
    return homeFound || route.isFirst;
  });
  if (!homeFound) navigator.pushReplacementNamed('/home');
}

/// Sur ordinateur, ajoute la barre de navigation compacte à gauche d'une
/// page ouverte par-dessus l'écran principal. Sur téléphone, la page reste
/// telle quelle (flèche de retour).
class WithAppNavigation extends StatelessWidget {
  const WithAppNavigation({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!isDesktop(context)) return child;
    return Row(
      children: [
        const CompactNavRail(),
        Container(width: 1, color: const Color(0xFFD8D0C0)),
        Expanded(child: child),
      ],
    );
  }
}

/// La grande barre verte de l'écran principal, repliée : logo, icônes avec
/// leur nom en petit, déconnexion en bas. L'onglet d'où l'on vient reste
/// en surbrillance.
class CompactNavRail extends StatelessWidget {
  const CompactNavRail({super.key});

  static const width = 84.0;

  Future<void> _logout(BuildContext context) async {
    await EcoDietApi().logout();
    currentTab.value = 0;
    if (!context.mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _sidebarColor,
      child: SizedBox(
        width: width,
        child: SafeArea(
          right: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 22, 12, 18),
                child: Tooltip(
                  message: 'Accueil',
                  child: InkWell(
                    onTap: () => goToTab(context, 0),
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Image.asset(
                        'lib/assets/logo/EcoDiet-Logo-beige.png',
                        height: 38,
                        semanticLabel: "Logo EcoDiet, retour à l'accueil",
                      ),
                    ),
                  ),
                ),
              ),
              const Divider(color: _dividerColor, height: 1),
              const SizedBox(height: 12),
              ValueListenableBuilder<int>(
                valueListenable: currentTab,
                builder: (context, selected, _) => Column(
                  children: [
                    for (var i = 0; i < appTabs.length; i++)
                      _RailItem(
                        icon: selected == i
                            ? appTabs[i].selectedIcon
                            : appTabs[i].icon,
                        label: appTabs[i].label,
                        selected: selected == i,
                        onTap: () => goToTab(context, i),
                      ),
                  ],
                ),
              ),
              const Spacer(),
              const Divider(color: _dividerColor, height: 1),
              const SizedBox(height: 8),
              _RailItem(
                icon: Icons.logout,
                label: 'Quitter',
                tooltip: 'Déconnexion',
                onTap: () => _logout(context),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.tooltip,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final color = selected ? Colors.white : _beige.withValues(alpha: 0.85);
    return Semantics(
      button: true,
      selected: selected,
      label: tooltip ?? label,
      excludeSemantics: true,
      child: Tooltip(
        message: tooltip ?? label,
        waitDuration: const Duration(milliseconds: 600),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: selected
                    ? Colors.white.withValues(alpha: 0.12)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Icon(icon, color: color, size: 22),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.fade,
                    softWrap: false,
                    style: TextStyle(
                      color: color,
                      fontSize: 11,
                      fontWeight:
                          selected ? FontWeight.w600 : FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
