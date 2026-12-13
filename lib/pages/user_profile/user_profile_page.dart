import 'package:flutter/material.dart';

import '../../services/social_service.dart' show PublicProfile;
import '../../widgets/account/profile_avatar.dart';
import '../../widgets/recipe/recipe_card.dart';
import '../../widgets/account/public_profile_editor.dart';
import '../../utils/app_colors.dart';
import 'user_profile_controller.dart';

const _green = AppColors.green;
const _greenLight = AppColors.lightGreen;
const _ink = AppColors.text;
const _background = AppColors.beige;

/// Largeur maximale du contenu sur grand écran.
const _maxContentWidth = 1000.0;

/// Profil public d'un membre : photo, pseudo, bio, compteurs, ses recettes,
/// et le bouton « S'abonner ».
class UserProfilePage extends StatefulWidget {
  const UserProfilePage({super.key, required this.userId, this.controller});

  final String? userId;

  /// Injectable pour les tests ; sinon créé à partir de [userId].
  final UserProfileController? controller;

  @override
  State<UserProfilePage> createState() => _UserProfilePageState();
}

class _UserProfilePageState extends State<UserProfilePage> {
  late final UserProfileController _c =
      widget.controller ?? UserProfileController(userId: widget.userId);

  @override
  void initState() {
    super.initState();
    _c.addListener(_onChanged);
    _c.load();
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

  Future<void> _toggleFollow() async {
    final refusal = await _c.toggleFollow(
      ensureProfile: (pseudo) => ensurePublicProfile(context,
          reason: "Pour t'abonner, choisis d'abord ton pseudo : "
              "c'est lui que verra @$pseudo."),
    );
    if (refusal == null || !mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(refusal)));
  }

  Future<void> _showList({required bool followers}) async {
    final profile = _c.profile;
    final read = _c.listReader(followers: followers);
    if (profile == null || read == null) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => _ProfileListSheet(
        title: followers ? 'Abonnés' : 'Abonnements',
        load: read(),
        emptyText: followers
            ? 'Personne ne suit encore @${profile.pseudo}.'
            : '@${profile.pseudo} ne suit encore personne.',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = _c.profile;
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
      body: _c.isLoading
          ? const Center(child: CircularProgressIndicator(color: _green))
          : profile == null
              ? Center(
                  child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(_c.error ?? 'Profil introuvable.',
                      textAlign: TextAlign.center),
                ))
              : RefreshIndicator(
                  color: _green,
                  onRefresh: _c.load,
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
          sliver: _c.recipes.isEmpty
              ? SliverToBoxAdapter(child: _emptyRecipes(profile))
              : SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    mainAxisExtent: 240,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, i) {
                      final recipe = _c.recipes[i];
                      return RecipeCard(
                        key: ValueKey(recipe.id),
                        recipe: recipe,
                        // Toutes les cartes sont de ce membre.
                        showAuthor: false,
                      );
                    },
                    childCount: _c.recipes.length,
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
    if (_c.isMe) {
      return OutlinedButton.icon(
        style: outlined,
        onPressed: () => showPublicProfileEditor(context, current: p),
        icon: const Icon(Icons.edit_outlined, size: 18),
        label: const Text('Modifier le profil'),
      );
    }
    if (_c.isFollowing) {
      return OutlinedButton.icon(
        style: outlined,
        onPressed: _c.isBusy ? null : _toggleFollow,
        icon: const Icon(Icons.check_rounded, size: 18),
        label: const Text('Abonné'),
      );
    }
    return FilledButton.icon(
      style: FilledButton.styleFrom(
          backgroundColor: _green, shape: shape, padding: padding),
      onPressed: _c.isBusy ? null : _toggleFollow,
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
          style:
              TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: _ink),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: _green.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            '${_c.recipes.length}',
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
            _c.isMe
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
                        leading:
                            ProfileAvatar(pseudo: p.pseudo, photo: p.photo),
                        title: Text('@${p.pseudo}'),
                        onTap: () {
                          final navigator = Navigator.of(context);
                          navigator.pop();
                          navigator
                              .pushNamed('/user', arguments: {'id': p.userId});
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
