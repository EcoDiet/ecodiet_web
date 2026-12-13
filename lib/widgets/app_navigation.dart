import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../services/ecodiet_api.dart';
import '../utils/responsive.dart';
import 'margin_wheel_scroll.dart';
import '../utils/app_colors.dart';

/// Au-delà de cette largeur de fenêtre, la barre affiche le nom des onglets
/// à côté des icônes ; en dessous, elle est repliée (nom en petit dessous).
const double kWideSidebarBreakpoint = 1100;

/// Onglet affiché par l'écran principal (`MainTabsPage`) : 0 Accueil, 1 Fil,
/// 2 Favoris, 3 Profil. Partagé avec la barre de navigation.
final ValueNotifier<int> currentTab = ValueNotifier<int>(0);

/// Navigateur de l'app : la barre est en dehors des pages, elle passe par
/// cette clé pour changer de page.
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

/// Suit la page affichée, pour masquer la barre sur la connexion et
/// l'inscription.
final AppPageTracker appPageTracker = AppPageTracker();

/// Pages où l'on n'est pas connecté : pas de barre.
const _pagesWithoutNavigation = {
  '/login',
  '/create_account',
  '/reset_password',
};

/// Un onglet de la navigation principale.
class AppTab {
  const AppTab(this.icon, this.selectedIcon, this.label);

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

const appTabs = [
  AppTab(Icons.home_outlined, Icons.home, 'Accueil'),
  AppTab(Icons.dynamic_feed_outlined, Icons.dynamic_feed, 'Fil'),
  AppTab(Icons.favorite_border, Icons.favorite, 'Favoris'),
  AppTab(Icons.person_outline, Icons.person, 'Profil'),
];

/// Les mêmes onglets, en icônes arrondies, pour la barre du bas du téléphone.
const _mobileTabs = [
  AppTab(Icons.home_outlined, Icons.home_rounded, 'Accueil'),
  AppTab(Icons.dynamic_feed_outlined, Icons.dynamic_feed_rounded, 'Fil'),
  AppTab(Icons.favorite_border_rounded, Icons.favorite_rounded, 'Favoris'),
  AppTab(Icons.person_outline_rounded, Icons.person_rounded, 'Profil'),
];

/// Affiche l'onglet [index] de l'écran principal, en fermant les pages
/// ouvertes par-dessus (recette, profil d'un membre…). Si l'app a été ouverte
/// directement sur une autre page, l'écran principal la remplace.
void goToTab(int index) {
  currentTab.value = index;
  final navigator = appNavigatorKey.currentState;
  if (navigator == null) return;
  var homeFound = false;
  navigator.popUntil((route) {
    if (route.settings.name == '/home') homeFound = true;
    return homeFound || route.isFirst;
  });
  if (!homeFound) navigator.pushReplacementNamed('/home');
}

/// Retient le nom de la page affichée (les boîtes de dialogue et panneaux
/// ne comptent pas).
class AppPageTracker extends NavigatorObserver {
  final ValueNotifier<String?> topPage = ValueNotifier<String?>(null);
  final List<Route<dynamic>> _stack = [];

  /// Oublie les pages suivies (tests : chaque test crée son navigateur).
  @visibleForTesting
  void reset() {
    _stack.clear();
    topPage.value = null;
  }

  void _update() {
    final pages = _stack.whereType<PageRoute<dynamic>>();
    final name = pages.isEmpty ? null : (pages.last.settings.name ?? '');
    // Le navigateur prévient pendant la construction de l'écran : la barre
    // se met à jour juste après.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance
          .addPostFrameCallback((_) => topPage.value = name);
    } else {
      topPage.value = name;
    }
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.add(route);
    _update();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.remove(route);
    _update();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.remove(route);
    _update();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final i = oldRoute == null ? -1 : _stack.indexOf(oldRoute);
    if (newRoute != null) {
      if (i >= 0) {
        _stack[i] = newRoute;
      } else {
        _stack.add(newRoute);
      }
    } else if (i >= 0) {
      _stack.removeAt(i);
    }
    _update();
  }
}

/// Cadre de l'app (`MaterialApp.builder`) : la barre de navigation est en
/// dehors des pages, elle reste fixe et seules les pages changent. À gauche
/// sur ordinateur, en bas sur téléphone.
class AppFrame extends StatelessWidget {
  const AppFrame({super.key, required this.child});

  /// Le navigateur et ses pages.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // La molette marche aussi dans les marges des pages.
    final pages = MarginWheelScroll(child: child);
    return ValueListenableBuilder<String?>(
      valueListenable: appPageTracker.topPage,
      builder: (context, page, _) {
        final visible = page == null
            ? EcoDietApi().isLoggedIn
            : !_pagesWithoutNavigation.contains(page);
        if (!visible) return pages;
        if (!isDesktop(context)) return _withBottomBar(context, pages);
        final wide = MediaQuery.sizeOf(context).width >= kWideSidebarBreakpoint;
        return Row(
          children: [
            AppSidebar(wide: wide),
            Container(width: 1, color: const Color(0xFFD8D0C0)),
            // Découpé à ses bords : pendant l'animation de changement de
            // page, l'ancienne page glisse vers la gauche et passerait
            // sinon par-dessus la barre.
            Expanded(child: ClipRect(child: pages)),
          ],
        );
      },
    );
  }

  /// Téléphone : les pages au-dessus, la barre en dessous (elle ne cache
  /// donc jamais le bas d'une page). Masquée quand le clavier est ouvert,
  /// pour laisser la place au champ en cours de saisie.
  Widget _withBottomBar(BuildContext context, Widget pages) {
    if (MediaQuery.viewInsetsOf(context).bottom > 0) return pages;
    return Column(
      children: [
        Expanded(
          child: ClipRect(
            // La barre gère le bas de l'écran (zone du geste d'accueil).
            child: MediaQuery.removePadding(
              context: context,
              removeBottom: true,
              child: pages,
            ),
          ),
        ),
        const AppBottomBar(),
      ],
    );
  }
}

/// Barre flottante du bas sur téléphone : Accueil, Fil, Favoris, Profil.
/// L'onglet en cours (ou d'où l'on vient) est mis en avant en orange.
class AppBottomBar extends StatelessWidget {
  const AppBottomBar({super.key});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.beige,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
          child: Container(
            height: 64,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(32),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.10),
                  blurRadius: 30,
                  offset: const Offset(0, 8),
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: ValueListenableBuilder<int>(
              valueListenable: currentTab,
              builder: (context, selected, _) => Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (var i = 0; i < _mobileTabs.length; i++)
                    _PillItem(
                      tab: _mobileTabs[i],
                      selected: selected == i,
                      onTap: () => goToTab(i),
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

class _PillItem extends StatelessWidget {
  const _PillItem({
    required this.tab,
    required this.selected,
    required this.onTap,
  });

  final AppTab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: tab.label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeInOut,
          padding: EdgeInsets.symmetric(
            horizontal: selected ? 18 : 14,
            vertical: 10,
          ),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.orangeDark.withValues(alpha: 0.12)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: Icon(
                  selected ? tab.selectedIcon : tab.icon,
                  key: ValueKey(selected),
                  color:
                      selected ? AppColors.orangeDark : const Color(0xFFB0B0B0),
                  size: 24,
                ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeInOut,
                child: selected
                    ? Row(
                        children: [
                          const SizedBox(width: 7),
                          Text(
                            tab.label,
                            style: const TextStyle(
                              color: AppColors.orangeDark,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.1,
                            ),
                          ),
                        ],
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Barre verte de navigation : logo, Accueil, Fil, Favoris, Profil et
/// déconnexion en bas. Large : nom à côté de l'icône ; repliée : nom en
/// petit sous l'icône. L'onglet en cours (ou d'où l'on vient) est en
/// surbrillance. Elle se resserre sur un écran bas (téléphone couché), puis
/// défile si cela ne suffit pas.
class AppSidebar extends StatelessWidget {
  const AppSidebar({super.key, required this.wide});

  final bool wide;

  static const wideWidth = 220.0;
  static const compactWidth = 84.0;

  /// Hauteur qu'il faut pour tout montrer sans se resserrer.
  static const _roomyHeight = 460.0;

  Future<void> _logout() async {
    await EcoDietApi().logout();
    currentTab.value = 0;
    appNavigatorKey.currentState
        ?.pushNamedAndRemoveUntil('/login', (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.darkGreen,
      child: SizedBox(
        width: wide ? wideWidth : compactWidth,
        child: SafeArea(
          right: false,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final height = constraints.maxHeight;
              final tight =
                  height < MediaQuery.textScalerOf(context).scale(_roomyHeight);
              return SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: height),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [_tabs(tight: tight), _bottom(tight: tight)],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  /// En haut : le logo et les onglets.
  Widget _tabs({required bool tight}) {
    return Column(
      children: [
        _logo(tight: tight),
        const Divider(color: AppColors.sidebarDivider, height: 1),
        SizedBox(height: _gap(tight: tight)),
        ValueListenableBuilder<int>(
          valueListenable: currentTab,
          builder: (context, selected, _) => Column(
            children: [
              for (var i = 0; i < appTabs.length; i++)
                _SidebarItem(
                  icon:
                      selected == i ? appTabs[i].selectedIcon : appTabs[i].icon,
                  label: appTabs[i].label,
                  selected: selected == i,
                  wide: wide,
                  tight: tight,
                  onTap: () => goToTab(i),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// En bas : la déconnexion.
  Widget _bottom({required bool tight}) {
    return Column(
      children: [
        const Divider(color: AppColors.sidebarDivider, height: 1),
        SizedBox(height: tight ? 4 : 8),
        _SidebarItem(
          icon: Icons.logout,
          label: wide ? 'Déconnexion' : 'Quitter',
          semanticLabel: 'Déconnexion',
          wide: wide,
          tight: tight,
          onTap: _logout,
        ),
        SizedBox(height: _gap(tight: tight)),
      ],
    );
  }

  double _gap({required bool tight}) => tight
      ? 4
      : wide
          ? 16
          : 12;

  EdgeInsets _logoPadding({required bool tight}) {
    if (tight) return const EdgeInsets.fromLTRB(12, 8, 12, 6);
    return wide
        ? const EdgeInsets.fromLTRB(20, 32, 20, 24)
        : const EdgeInsets.fromLTRB(12, 22, 12, 18);
  }

  Widget _logo({required bool tight}) {
    return Semantics(
      button: true,
      label: "Logo EcoDiet, retour à l'accueil",
      excludeSemantics: true,
      child: InkWell(
        onTap: () => goToTab(0),
        child: Padding(
          padding: _logoPadding(tight: tight),
          child: Column(
            children: [
              Image.asset(
                'lib/assets/logo/EcoDiet-Logo-beige.png',
                height: wide && !tight ? 52 : 38,
              ),
              if (wide && !tight) ...[
                const SizedBox(height: 10),
                const Text(
                  'Mangez naturellement',
                  style: TextStyle(color: AppColors.beige, fontSize: 11),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.wide,
    required this.tight,
    this.selected = false,
    this.semanticLabel,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool wide;

  /// Écran bas : moins d'espace autour de l'icône et du nom.
  final bool tight;
  final bool selected;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final color = selected ? Colors.white : AppColors.beige;
    final text = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.fade,
      softWrap: false,
      style: TextStyle(
        color: color,
        fontSize: wide ? 14 : 11,
        fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
      ),
    );
    final iconWidget = Icon(icon, color: color, size: 22);
    return Semantics(
      button: true,
      selected: selected,
      label: semanticLabel ?? label,
      excludeSemantics: true,
      child: Padding(
        padding: EdgeInsets.symmetric(
            horizontal: wide ? 12 : 10, vertical: tight ? 1 : 3),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(wide ? 10 : 12),
          child: Container(
            width: double.infinity,
            padding: wide
                ? EdgeInsets.symmetric(horizontal: 16, vertical: tight ? 8 : 12)
                : EdgeInsets.symmetric(vertical: tight ? 4 : 10),
            decoration: BoxDecoration(
              color: selected
                  ? Colors.white.withValues(alpha: wide ? 0.10 : 0.12)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(wide ? 10 : 12),
            ),
            child: wide
                ? Row(children: [
                    iconWidget,
                    const SizedBox(width: 14),
                    Expanded(child: text),
                  ])
                : Column(children: [
                    iconWidget,
                    SizedBox(height: tight ? 2 : 4),
                    text,
                  ]),
          ),
        ),
      ),
    );
  }
}
