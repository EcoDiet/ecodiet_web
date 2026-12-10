import 'package:flutter/material.dart';

import '../services/ecodiet_api.dart';
import '../services/favorites_service.dart';
import '../services/social_service.dart';
import '../widgets/profile_avatar.dart';
import 'home/home_models.dart';
import 'home/recipe_card.dart';
import 'profile/public_profile_editor.dart';

const _green = Color(0xFF2F6B3F);
const _greenLight = Color(0xFF63A96E);
const _ink = Color(0xFF1F2E1F);
const _background = Color(0xFFF5ECD9);

/// Largeur maximale du contenu sur grand écran.
const _maxContentWidth = 1000.0;

/// Profil public d'un membre : photo, pseudo, bio, compteurs, ses recettes,
/// et le bouton « S'abonner ».
class UserProfilePage extends StatefulWidget {
  const UserProfilePage({super.key, required this.userId});

  final String? userId;

  @override
  State<UserProfilePage> createState() => _UserProfilePageState();
}

class _UserProfilePageState extends State<UserProfilePage> {
  final _api = EcoDietApi();
  PublicProfile? _profile;
  /// Recettes du profil, prêtes pour les cartes de l'accueil (scores calculés
  /// une fois au chargement).
  List<RecipeDisplayModel> _recipes = const [];
  bool _following = false;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  bool get _isMe =>
      widget.userId != null && widget.userId == _api.supabaseUserId;

  @override
  void initState() {
    super.initState();
    SocialService.changes.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    SocialService.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final social = _api.social;
    final id = widget.userId;
    if (social == null || id == null) {
      setState(() {
        _loading = false;
        _error = social == null
            ? 'Connecte-toi pour voir les profils.'
            : 'Profil introuvable.';
      });
      return;
    }
    try {
      final results = await Future.wait([
        social.profileById(id),
        _api.getRecipesByAuthor(id),
        if (!_isMe) social.isFollowing(id),
      ]);
      if (!mounted) return;
      setState(() {
        _profile = results[0] as PublicProfile?;
        // Le cœur des cartes lit FavoritesService : pas besoin des favoris.
        _recipes = (results[1] as List)
            .map((r) => RecipeDisplayModel.fromPreview(r, const {}))
            .toList();
        _following = !_isMe && results[2] as bool;
        _loading = false;
        _error = _profile == null
            ? "Ce membre n'a pas encore de profil public."
            : null;
      });
    } on SocialException catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Profil indisponible : vérifie ta connexion.';
        });
      }
    }
  }

  Future<void> _toggleFollow() async {
    final social = _api.social;
    final profile = _profile;
    if (social == null || profile == null) return;
    if (!_following &&
        !await ensurePublicProfile(context,
            reason: "Pour t'abonner, choisis d'abord ton pseudo : "
                "c'est lui que verra @${profile.pseudo}.")) {
      return;
    }
    setState(() => _busy = true);
    try {
      if (_following) {
        await social.unfollow(profile.userId);
      } else {
        await social.follow(profile.userId);
      }
      // SocialService.changes recharge la page (compteurs et bouton).
    } on SocialException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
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

  Future<void> _showList({required bool followers}) async {
    final social = _api.social;
    final profile = _profile;
    if (social == null || profile == null) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => _ProfileListSheet(
        title: followers ? 'Abonnés' : 'Abonnements',
        load: followers
            ? social.followers(profile.userId)
            : social.following(profile.userId),
        emptyText: followers
            ? 'Personne ne suit encore @${profile.pseudo}.'
            : '@${profile.pseudo} ne suit encore personne.',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = _profile;
    return Scaffold(
      backgroundColor: _background,
      // Le pseudo est dans l'en-tête : la barre ne garde que le retour.
      appBar: AppBar(
        backgroundColor: _background,
        foregroundColor: _green,
        iconTheme: const IconThemeData(color: _green),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 48,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _green))
          : profile == null
              ? Center(
                  child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(_error ?? 'Profil introuvable.',
                      textAlign: TextAlign.center),
                ))
              : RefreshIndicator(
                  color: _green,
                  onRefresh: _load,
                  child: LayoutBuilder(
                    builder: (context, constraints) =>
                        _content(profile, constraints.maxWidth),
                  ),
                ),
    );
  }

  /// En-tête, titre « Recettes » puis la grille. La grille est construite au
  /// fil du défilement : un profil peut porter des centaines de recettes.
  Widget _content(PublicProfile profile, double width) {
    final narrow = width < 600;
    final side = width > _maxContentWidth + 64
        ? (width - _maxContentWidth) / 2
        : narrow
            ? 16.0
            : 32.0;
    final contentWidth = width - 2 * side;
    // Comme à l'accueil : une colonne sur téléphone, sinon les badges des
    // cartes se chevauchent.
    final columns = contentWidth >= 960
        ? 4
        : contentWidth >= 720
            ? 3
            : contentWidth >= 480
                ? 2
                : 1;
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(side, 4, side, 0),
          sliver: SliverToBoxAdapter(child: _header(profile, narrow: narrow)),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(side, 32, side, 14),
          sliver: SliverToBoxAdapter(child: _recipesTitle()),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(side, 0, side, 48),
          sliver: _recipes.isEmpty
              ? SliverToBoxAdapter(child: _emptyRecipes(profile))
              : SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    mainAxisExtent: 210,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, i) {
                      final recipe = _recipes[i];
                      return RecipeCard(
                        key: ValueKey(recipe.id),
                        recipe: recipe,
                        onToggleFavorite: () => _toggleFavorite(recipe),
                        fillWidth: true,
                        // Toutes les cartes sont de ce membre.
                        showAuthor: false,
                      );
                    },
                    childCount: _recipes.length,
                  ),
                ),
        ),
      ],
    );
  }

  /// Carte blanche : bandeau vert, photo qui le chevauche, bouton à droite,
  /// puis pseudo, bio et compteurs.
  Widget _header(PublicProfile p, {required bool narrow}) {
    final bannerHeight = narrow ? 84.0 : 112.0;
    final avatarRadius = narrow ? 40.0 : 50.0;
    const ring = 4.0;
    final padding = narrow ? 18.0 : 28.0;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: bannerHeight,
            child: const _Banner(),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
                padding, bannerHeight - avatarRadius - ring, padding, padding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(ring),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.08),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                      child: ProfileAvatar(
                          pseudo: p.pseudo,
                          photo: p.photo,
                          radius: avatarRadius),
                    ),
                    const Spacer(),
                    _actionButton(p),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        '@${p.pseudo}',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: narrow ? 21 : 24,
                          fontWeight: FontWeight.bold,
                          color: _ink,
                        ),
                      ),
                    ),
                    if (p.official) ...[
                      const SizedBox(width: 6),
                      const OfficialBadge(size: 22),
                    ],
                  ],
                ),
                if (p.official) ...[
                  const SizedBox(height: 2),
                  const Text(
                    "Compte officiel d'EcoDiet",
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: _green,
                    ),
                  ),
                ],
                if (p.bio.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: Text(
                      p.bio,
                      style: TextStyle(
                          fontSize: 15, height: 1.45, color: Colors.grey[800]),
                    ),
                  ),
                ],
                SizedBox(height: narrow ? 18 : 16),
                _stats(p, narrow: narrow),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionButton(PublicProfile p) {
    const shape = StadiumBorder();
    const padding = EdgeInsets.symmetric(horizontal: 18, vertical: 12);
    final outlined = OutlinedButton.styleFrom(
      foregroundColor: _green,
      side: BorderSide(color: _green.withValues(alpha: 0.45)),
      shape: shape,
      padding: padding,
    );
    if (_isMe) {
      return OutlinedButton.icon(
        style: outlined,
        onPressed: () => showPublicProfileEditor(context, current: p),
        icon: const Icon(Icons.edit_outlined, size: 18),
        label: const Text('Modifier le profil'),
      );
    }
    if (_following) {
      return OutlinedButton.icon(
        style: outlined,
        onPressed: _busy ? null : _toggleFollow,
        icon: const Icon(Icons.check_rounded, size: 18),
        label: const Text('Abonné'),
      );
    }
    return FilledButton.icon(
      style: FilledButton.styleFrom(
          backgroundColor: _green, shape: shape, padding: padding),
      onPressed: _busy ? null : _toggleFollow,
      icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
      label: const Text("S'abonner"),
    );
  }

  /// Compteurs ; les abonnés et abonnements ouvrent leur liste. Sur
  /// téléphone, le nombre au-dessus du mot, sur toute la largeur ; sinon en
  /// ligne (« 300 recettes »), alignés sur le pseudo.
  Widget _stats(PublicProfile p, {required bool narrow}) {
    final stats = [
      (p.recipeCount, 'recette', null),
      (p.followerCount, 'abonné', () => _showList(followers: true)),
      (p.followingCount, 'abonnement', () => _showList(followers: false)),
    ];
    if (narrow) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: _background.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            for (final (count, word, onTap) in stats)
              Expanded(child: _stat(count, word, onTap, stacked: true)),
          ],
        ),
      );
    }
    return Transform.translate(
      offset: const Offset(-6, 0),
      child: Wrap(
        spacing: 12,
        runSpacing: 4,
        children: [
          for (final (count, word, onTap) in stats) _stat(count, word, onTap),
        ],
      ),
    );
  }

  Widget _stat(int count, String word, VoidCallback? onTap,
      {bool stacked = false}) {
    final label = '$word${count > 1 ? 's' : ''}';
    final child = stacked
        ? Column(
            children: [
              Text('$count',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold, color: _ink)),
              Text(label,
                  style: TextStyle(fontSize: 13, color: Colors.grey[700])),
            ],
          )
        : Text.rich(
            TextSpan(children: [
              TextSpan(
                text: '$count ',
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.bold, color: _ink),
              ),
              TextSpan(
                text: label,
                style: TextStyle(fontSize: 15, color: Colors.grey[700]),
              ),
            ]),
          );
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: child,
      ),
    );
  }

  Widget _recipesTitle() {
    return Row(
      children: [
        const Text(
          'Recettes',
          style: TextStyle(
              fontSize: 20, fontWeight: FontWeight.bold, color: _ink),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: _green.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            '${_recipes.length}',
            style: const TextStyle(
                fontSize: 13, fontWeight: FontWeight.w600, color: _green),
          ),
        ),
      ],
    );
  }

  Widget _emptyRecipes(PublicProfile p) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(Icons.restaurant_menu_rounded,
              size: 36, color: _green.withValues(alpha: 0.5)),
          const SizedBox(height: 10),
          Text(
            _isMe
                ? "Tu n'as encore publié aucune recette."
                : "@${p.pseudo} n'a encore publié aucune recette.",
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, color: Colors.grey[700]),
          ),
        ],
      ),
    );
  }
}

/// Bandeau vert du haut de l'en-tête, avec une grande feuille en filigrane.
class _Banner extends StatelessWidget {
  const _Banner();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [_green, _greenLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned(
            right: -18,
            top: -26,
            child: Icon(Icons.eco_rounded,
                size: 150, color: Colors.white.withValues(alpha: 0.12)),
          ),
        ],
      ),
    );
  }
}

/// Liste d'abonnés ou d'abonnements, dans un panneau du bas.
class _ProfileListSheet extends StatelessWidget {
  const _ProfileListSheet({
    required this.title,
    required this.load,
    required this.emptyText,
  });

  final String title;
  final Future<List<PublicProfile>> load;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
            minWidth: double.infinity,
            maxHeight: MediaQuery.sizeOf(context).height * 0.7),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Flexible(
              child: FutureBuilder<List<PublicProfile>>(
                future: load,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text('${snapshot.error}'),
                    );
                  }
                  final list = snapshot.data;
                  if (list == null) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(),
                    );
                  }
                  if (list.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(emptyText),
                    );
                  }
                  return ListView.builder(
                    shrinkWrap: true,
                    itemCount: list.length,
                    itemBuilder: (context, i) {
                      final p = list[i];
                      return ListTile(
                        leading: ProfileAvatar(pseudo: p.pseudo, photo: p.photo),
                        title: Text('@${p.pseudo}'),
                        onTap: () {
                          final navigator = Navigator.of(context);
                          navigator.pop();
                          navigator.pushNamed('/user',
                              arguments: {'id': p.userId});
                        },
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
