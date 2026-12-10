import 'package:flutter/material.dart';

import '../models/recette.dart';
import '../services/ecodiet_api.dart';
import '../services/favorites_service.dart';
import '../services/review_service.dart' show ReviewService, relativeDate;
import '../services/social_service.dart';
import '../utils/responsive.dart';
import '../widgets/carbon_badge.dart';
import '../widgets/cover_network_image.dart';
import '../widgets/health_badge.dart';
import '../widgets/profile_avatar.dart';
import '../widgets/season_badge.dart';
import 'home/home_models.dart';
import 'home/recipe_card.dart' show GoalFitPill;
import 'recipe_infos/reviews_section.dart' show formatRating;
import '../utils/text_labels.dart';

const _green = Color(0xFF2F6B3F);
const _ink = Color(0xFF1F2E1F);
const _background = Color(0xFFF5ECD9);

/// Fil : les recettes des comptes que l'on suit, de la plus récente à la plus
/// ancienne. Tant qu'il est vide, propose les dernières recettes des membres
/// pour trouver des comptes à suivre.
class FeedPage extends StatefulWidget {
  const FeedPage({super.key});

  @override
  State<FeedPage> createState() => _FeedPageState();
}

class _FeedPageState extends State<FeedPage> {
  final _api = EcoDietApi();

  List<RecipeDisplayModel> _feed = const [];
  List<RecipeDisplayModel> _discover = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    SocialService.changes.addListener(_reload);
    ReviewService.changes.addListener(_reload);
    _api.loadGoal();
    _load();
  }

  @override
  void dispose() {
    SocialService.changes.removeListener(_reload);
    ReviewService.changes.removeListener(_reload);
    super.dispose();
  }

  void _reload() => _load();

  Future<void> _load() async {
    if (_api.social == null) {
      setState(() => _loading = false);
      return;
    }
    setState(() {
      _loading = _feed.isEmpty && _discover.isEmpty;
      _error = null;
    });
    try {
      // Le cœur lit FavoritesService directement : pas besoin des favoris ici.
      RecipeDisplayModel display(RecettePreview r) =>
          RecipeDisplayModel.fromPreview(r, const {});
      final feed = (await _api.getFollowingFeed()).map(display).toList();
      final discover = feed.isEmpty
          ? (await _api.getRecentMemberRecipes()).map(display).toList()
          : const <RecipeDisplayModel>[];
      if (!mounted) return;
      setState(() {
        _feed = feed;
        _discover = discover;
        _loading = false;
      });
    } on SocialException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _toggleFavorite(RecipeDisplayModel recipe) async {
    final nowFavorite = !FavoritesService().isFavorite(recipe.id);
    if (nowFavorite) {
      FavoritesService().addFavorite(FavoriteRecipe(
        id: recipe.id,
        title: recipe.title,
        category: recipe.category,
        duration: recipe.duration,
        imageUrl: recipe.imageUrl,
      ));
    } else {
      FavoritesService().removeFavorite(recipe.id);
    }
    await _api.toggleFavorite(recipe.id, favorite: nowFavorite);
  }

  @override
  Widget build(BuildContext context) {
    final desktop = isDesktop(context);
    return Scaffold(
      backgroundColor: _background,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: _green,
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
                desktop ? 32 : 16, desktop ? 32 : 20, desktop ? 32 : 16, 110),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: _content(),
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
    final header = [
      const Text('Fil',
          style: TextStyle(
              fontSize: 28, fontWeight: FontWeight.bold, color: _ink)),
      const SizedBox(height: 4),
      Text('Les nouvelles recettes des membres que tu suis',
          style: TextStyle(fontSize: 14, color: Colors.grey[700])),
      const SizedBox(height: 20),
    ];

    if (_api.social == null) {
      return [
        ...header,
        _Notice(
          icon: Icons.person_outline_rounded,
          text: 'Connecte-toi pour suivre des membres et voir leurs recettes '
              'ici.',
          action: 'Se connecter',
          onAction: () => Navigator.pushNamed(context, '/login'),
        ),
      ];
    }
    if (_loading) {
      return [
        ...header,
        const Padding(
          padding: EdgeInsets.only(top: 40),
          child: Center(child: CircularProgressIndicator(color: _green)),
        ),
      ];
    }
    if (_error != null) {
      return [
        ...header,
        _Notice(
          icon: Icons.wifi_off_rounded,
          text: _error!,
          action: 'Réessayer',
          onAction: _load,
        ),
      ];
    }
    if (_feed.isEmpty) {
      return [
        ...header,
        const _Notice(
          icon: Icons.group_add_outlined,
          text: 'Ton fil est vide pour le moment. Abonne-toi à des membres : '
              'touche le pseudo d’un auteur pour ouvrir son profil, puis '
              '« Suivre ».',
        ),
        if (_discover.isNotEmpty) ...[
          const SizedBox(height: 24),
          const Text('Dernières recettes des membres',
              style: TextStyle(
                  fontSize: 18, fontWeight: FontWeight.w700, color: _ink)),
          const SizedBox(height: 12),
          for (final recipe in _discover) _post(recipe),
        ],
      ];
    }
    return [
      ...header,
      for (final recipe in _feed) _post(recipe),
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(
          _feed.length > 1
              ? 'Tu as vu les ${_feed.length} recettes de ton fil.'
              : 'Tu as vu la recette de ton fil.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: Colors.grey[600]),
        ),
      ),
    ];
  }

  Widget _post(RecipeDisplayModel recipe) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: FeedPost(
          recipe: recipe,
          onToggleFavorite: () => _toggleFavorite(recipe),
        ),
      );
}

/// Message du fil (vide, hors ligne, sans compte), avec un bouton éventuel.
class _Notice extends StatelessWidget {
  const _Notice({
    required this.icon,
    required this.text,
    this.action,
    this.onAction,
  });

  final IconData icon;
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _green.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: _green),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text,
                    style: const TextStyle(
                        fontSize: 14, height: 1.4, color: _ink)),
                if (action != null) ...[
                  const SizedBox(height: 10),
                  FilledButton(
                    onPressed: onAction,
                    style: FilledButton.styleFrom(backgroundColor: _green),
                    child: Text(action!),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Une recette du fil : l'auteur, la photo avec ses notes, le titre.
class FeedPost extends StatelessWidget {
  const FeedPost({
    super.key,
    required this.recipe,
    required this.onToggleFavorite,
  });

  final RecipeDisplayModel recipe;
  final VoidCallback onToggleFavorite;

  void _openRecipe(BuildContext context) => Navigator.pushNamed(
        context,
        '/recipe',
        arguments: {
          'id': recipe.id,
          'title': recipe.title,
          'description': recipe.category,
          'duration': recipe.duration,
        },
      );

  @override
  Widget build(BuildContext context) {
    final pseudo = recipe.authorPseudo;
    final authorId = recipe.authorId;
    final date = recipe.createdAt;
    final details = [
      if (recipe.rating != null)
        '★ ${formatRating(recipe.rating!)} (${recipe.ratingCount})',
      typeDisplayLabel(recipe.category),
      if (recipe.duration.isNotEmpty) recipe.duration,
    ].where((part) => part.isNotEmpty).join(' · ');

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Auteur et date.
          InkWell(
            onTap: authorId == null
                ? null
                : () => Navigator.pushNamed(context, '/user',
                    arguments: {'id': authorId}),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Row(
                children: [
                  ProfileAvatar(
                      pseudo: pseudo ?? '?',
                      photo: recipe.authorPhoto,
                      radius: 17),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(pseudo == null ? 'Un membre' : '@$pseudo',
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, color: _ink)),
                        if (date != null)
                          Text(relativeDate(date.toLocal()),
                              style: TextStyle(
                                  fontSize: 12, color: Colors.grey[600])),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Photo et notes.
          Semantics(
            button: true,
            label: 'Ouvrir la recette ${recipe.title}',
            child: InkWell(
              onTap: () => _openRecipe(context),
              child: AspectRatio(
                aspectRatio: 4 / 3,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFF2F6B3F), Color(0xFF63A96E)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: Center(
                        child: Icon(Icons.eco,
                            size: 56,
                            color: Colors.white.withValues(alpha: 0.6)),
                      ),
                    ),
                    if (recipe.imageUrl != null)
                      CoverNetworkImage(imageUrl: recipe.imageUrl!),
                    if (recipe.inSeason)
                      const Positioned(top: 10, left: 10, child: SeasonBadge()),
                    Positioned(
                      bottom: 10,
                      left: 10,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (recipe.carbon != null)
                            CarbonBadge(carbon: recipe.carbon!),
                          if (recipe.carbon != null && recipe.health != null)
                            const SizedBox(width: 4),
                          if (recipe.health != null)
                            HealthBadge(nutrition: recipe.health!),
                        ],
                      ),
                    ),
                    Positioned(
                      bottom: 10,
                      right: 10,
                      child: GoalFitPill(recipe: recipe),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Titre, note, catégorie, favori.
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 4, 12),
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => _openRecipe(context),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(recipe.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: _ink)),
                        const SizedBox(height: 3),
                        Text(details,
                            style:
                                const TextStyle(fontSize: 13, color: _green)),
                      ],
                    ),
                  ),
                ),
                _FavoriteIcon(recipeId: recipe.id, onToggle: onToggleFavorite),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Cœur des favoris, à jour quand un favori change ailleurs.
class _FavoriteIcon extends StatelessWidget {
  const _FavoriteIcon({required this.recipeId, required this.onToggle});

  final String recipeId;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: FavoritesService(),
      builder: (context, _) {
        final favorite = FavoritesService().isFavorite(recipeId);
        return IconButton(
          tooltip: favorite ? 'Retirer des favoris' : 'Ajouter aux favoris',
          onPressed: onToggle,
          icon: Icon(
            favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            color: const Color(0xFFEA853D),
          ),
        );
      },
    );
  }
}
