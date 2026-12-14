import 'package:flutter/material.dart';

import '../../models/recipe_display.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
import '../../utils/responsive.dart';
import '../../utils/text_labels.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_empty_state.dart';
import '../../widgets/app_message.dart';
import '../../widgets/section_title.dart';
import 'feed_controller.dart';
import 'feed_widgets.dart';

/// Fil : les recettes des comptes que l'on suit, de la plus récente à la plus
/// ancienne. Tant qu'il est vide, propose les dernières recettes des membres
/// pour trouver des comptes à suivre.
class FeedPage extends StatefulWidget {
  const FeedPage({super.key, this.controller});

  /// Injectable pour les tests.
  final FeedController? controller;

  @override
  State<FeedPage> createState() => _FeedPageState();
}

class _FeedPageState extends State<FeedPage> {
  late final FeedController _c = widget.controller ?? FeedController();

  @override
  void initState() {
    super.initState();
    _c.addListener(_onChanged);
    _c.start();
  }

  @override
  void dispose() {
    _c.removeListener(_onChanged);
    if (widget.controller == null) _c.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _toggleFavorite(RecipeDisplayModel recipe) async {
    // Préparé avant l'envoi : un refus se dit même si la page est fermée.
    final say = appMessenger(context);
    final saved = await _c.toggleFavorite(recipe);
    if (!saved && _c.isLoggedIn) say(notSavedMessage);
  }

  @override
  Widget build(BuildContext context) {
    final desktop = isDesktop(context);
    final side = desktop ? AppSpacing.xxl : AppSpacing.l;
    return Scaffold(
      backgroundColor: AppColors.beige,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.green,
          onRefresh: _c.load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(side,
                desktop ? AppSpacing.xl : AppSpacing.l, side, AppSpacing.xxl),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Semantics(
                        header: true,
                        child: Text('Fil', style: AppTextStyles.pageTitle),
                      ),
                      Text('Les nouvelles recettes des membres que tu suis',
                          style: AppTextStyles.detail),
                      const SizedBox(height: AppSpacing.l),
                      ..._content(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _content() {
    if (!_c.hasAccess) {
      return [
        AppEmptyState(
          icon: Icons.person_outline_rounded,
          title: 'Connecte-toi pour suivre des membres et voir leurs recettes '
              'ici.',
          action: AppButton.primary(
              label: 'Se connecter',
              onPressed: () => Navigator.pushNamed(context, '/login')),
        ),
      ];
    }
    if (_c.isLoading) {
      return const [
        Padding(
          padding: EdgeInsets.only(top: AppSpacing.xxl),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }
    if (_c.error case final error?) {
      return [
        AppEmptyState(
            icon: Icons.wifi_off_rounded, title: error, onRetry: _c.load),
      ];
    }
    if (_c.feed.isEmpty) {
      return [
        const AppEmptyState(
          icon: Icons.group_add_outlined,
          title: 'Ton fil est vide pour le moment.',
          message: 'Abonne-toi à des membres : touche le pseudo d’un auteur '
              'pour ouvrir son profil, puis « Suivre ».',
        ),
        if (_c.suggestions.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.l),
          const SectionTitle('Dernières recettes des membres'),
          const SizedBox(height: AppSpacing.s),
          for (final recipe in _c.suggestions) _post(recipe),
        ],
      ];
    }
    return [
      for (final recipe in _c.feed) _post(recipe),
      Text(
        _c.feed.length > 1
            ? 'Tu as vu les ${_c.feed.length} recettes de ton fil.'
            : 'Tu as vu la recette de ton fil.',
        textAlign: TextAlign.center,
        style: AppTextStyles.detail,
      ),
    ];
  }

  Widget _post(RecipeDisplayModel recipe) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.l),
        child: FeedPost(
          recipe: recipe,
          onToggleFavorite: () => _toggleFavorite(recipe),
        ),
      );
}
