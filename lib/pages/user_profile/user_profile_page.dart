import 'package:flutter/material.dart';

import '../../models/public_profile.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
import '../../utils/responsive.dart';
import '../../widgets/account/public_profile_editor.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_empty_state.dart';
import '../../widgets/app_message.dart';
import '../../widgets/app_sheet.dart';
import '../../widgets/recipe/recipe_card.dart';
import '../../widgets/section_title.dart';
import 'user_profile_controller.dart';
import 'user_profile_widgets.dart';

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
    showAppMessage(context, refusal);
  }

  Future<void> _showList({required bool followers}) async {
    final profile = _c.profile;
    final read = _c.listReader(followers: followers);
    if (profile == null || read == null) return;
    await showAppSheet<void>(
      context,
      title: followers ? 'Abonnés' : 'Abonnements',
      builder: (_) => ProfileList(
        load: read(),
        emptyText: followers
            ? 'Personne ne suit encore @${profile.pseudo}.'
            : '@${profile.pseudo} ne suit encore personne.',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.beige,
      // Le pseudo est dans l'en-tête : la barre ne garde que le retour.
      appBar: AppBar(
        backgroundColor: AppColors.beige,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        leadingWidth: AppBackButton.leadingWidth(context),
        leading: Navigator.canPop(context)
            ? Center(
                child: AppBackButton(onPressed: () => Navigator.pop(context)))
            : null,
      ),
      body: LayoutBuilder(
        builder: (context, constraints) => _content(constraints.maxWidth),
      ),
    );
  }

  Widget _content(double width) {
    if (_c.isLoading) return const Center(child: CircularProgressIndicator());
    final margin = isDesktop(context) ? AppSpacing.xxl : AppSpacing.l;
    final side = width > _maxContentWidth + 2 * margin
        ? (width - _maxContentWidth) / 2
        : margin;
    final profile = _c.profile;
    if (profile == null) {
      return SingleChildScrollView(
        padding: EdgeInsets.symmetric(horizontal: side, vertical: AppSpacing.l),
        child: AppEmptyState(
            icon: Icons.person_off_outlined,
            title: _c.error ?? 'Profil introuvable.'),
      );
    }
    return RefreshIndicator(
      color: AppColors.green,
      onRefresh: _c.load,
      child: _profile(profile, side: side, contentWidth: width - 2 * side),
    );
  }

  /// En-tête, titre « Recettes » puis la grille. La grille est construite au
  /// fil du défilement : un profil peut porter des centaines de recettes.
  Widget _profile(PublicProfile profile,
      {required double side, required double contentWidth}) {
    final recipes = _c.recipes;
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(side, AppSpacing.xs, side, 0),
          // Sans numéro par élément : il réunirait tout l'en-tête en un seul
          // titre pour les lecteurs d'écran.
          sliver: SliverList.list(addSemanticIndexes: false, children: [
            UserProfileHeader(
              profile: profile,
              action: _action(profile),
              onShowFollowers: () => _showList(followers: true),
              onShowFollowing: () => _showList(followers: false),
            ),
            const SizedBox(height: AppSpacing.l),
            SectionTitle('Recettes', count: recipes.length),
            const SizedBox(height: AppSpacing.s),
          ]),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(side, 0, side, AppSpacing.xxl),
          sliver: recipes.isEmpty
              ? SliverToBoxAdapter(
                  child: AppEmptyState(
                    icon: Icons.restaurant_menu_rounded,
                    title: _c.isMe
                        ? "Tu n'as encore publié aucune recette."
                        : "@${profile.pseudo} n'a encore publié aucune "
                            'recette.',
                  ),
                )
              : SliverGrid.builder(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    // Comme à l'accueil : une colonne sur téléphone, sinon les
                    // badges des cartes se chevauchent.
                    crossAxisCount: switch (contentWidth) {
                      >= 960 => 4,
                      >= 720 => 3,
                      >= 480 => 2,
                      _ => 1,
                    },
                    crossAxisSpacing: AppSpacing.m,
                    mainAxisSpacing: AppSpacing.m,
                    mainAxisExtent: 240,
                  ),
                  itemCount: recipes.length,
                  itemBuilder: (_, i) => RecipeCard(
                    key: ValueKey(recipes[i].id),
                    recipe: recipes[i],
                    // Toutes les cartes sont de ce membre.
                    showAuthor: false,
                  ),
                ),
        ),
      ],
    );
  }

  Widget _action(PublicProfile profile) {
    if (_c.isMe) {
      return AppButton.secondary(
          label: 'Modifier le profil',
          icon: Icons.edit_outlined,
          onPressed: () => showPublicProfileEditor(context, current: profile));
    }
    final onPressed = _c.isBusy ? null : _toggleFollow;
    return _c.isFollowing
        ? AppButton.secondary(
            label: 'Abonné', icon: Icons.check_rounded, onPressed: onPressed)
        : AppButton.primary(
            label: "S'abonner",
            icon: Icons.person_add_alt_1_rounded,
            onPressed: onPressed);
  }
}
