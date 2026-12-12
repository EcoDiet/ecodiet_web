import 'package:flutter/material.dart';

import '../../models/recipe.dart';
import '../../services/ecodiet_api.dart';
import '../../services/recipe_publisher.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_dialog.dart';
import '../../widgets/app_empty_state.dart';
import '../../widgets/app_message.dart';
import '../../widgets/cover_network_image.dart';
import '../../widgets/section_title.dart';
import 'public_profile_editor.dart';

/// Texte de la boîte qui demande un pseudo avant de publier.
const _publishReason =
    'Tes recettes seront signées de ton pseudo : choisis-le avant de publier.';

/// « Mes recettes » sur le profil : les recettes publiées par la personne
/// connectée, pour les ouvrir ou les supprimer, et un bouton pour en publier.
/// N'apparaît pas sans compte Supabase.
class MyRecipesSection extends StatefulWidget {
  const MyRecipesSection({super.key, this.sideMargin = 0});

  /// Marge de chaque côté, que les cartes traversent en défilant : sur
  /// téléphone, elles vont ainsi jusqu'au bord de l'écran.
  final double sideMargin;

  @override
  State<MyRecipesSection> createState() => _MyRecipesSectionState();
}

class _MyRecipesSectionState extends State<MyRecipesSection> {
  final _api = EcoDietApi();
  List<RecipePreview>? _recipes;
  final _deleting = <String>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final recipes = await _api.getMyPublishedRecipes();
    if (mounted) setState(() => _recipes = recipes);
  }

  Future<void> _publish() async {
    if (!await ensurePublicProfile(context, reason: _publishReason)) return;
    if (!mounted) return;
    await Navigator.pushNamed(context, '/publish');
    if (mounted) await _load();
  }

  Future<void> _delete(RecipePreview recipe) async {
    final publisher = _api.recipePublisher;
    if (publisher == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AppDialog(
        title: 'Supprimer cette recette\u00a0?',
        content: Text(
            '« ${recipe.title} » et sa photo seront supprimées pour tout le monde. '
            'C\'est définitif.'),
        actions: [
          AppButton.quiet(
              label: 'Annuler', onPressed: () => Navigator.pop(context, false)),
          AppButton.danger(
              label: 'Supprimer',
              onPressed: () => Navigator.pop(context, true)),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _deleting.add(recipe.recipeId));
    try {
      await publisher.delete(recipeId: recipe.recipeId, photo: recipe.photo);
      _api.invalidateCatalogCache();
      if (!mounted) return;
      showAppMessage(context, 'Recette supprimée.');
      await _load();
    } on PublishException catch (e) {
      if (!mounted) return;
      showAppMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _deleting.remove(recipe.recipeId));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_api.recipePublisher == null) return const SizedBox.shrink();
    final margin = EdgeInsets.symmetric(horizontal: widget.sideMargin);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: margin,
          child: SectionTitle(
            'Mes recettes',
            action: AppButton.primary(
                label: 'Publier', icon: Icons.add_rounded, onPressed: _publish),
          ),
        ),
        const SizedBox(height: AppSpacing.m),
        switch (_recipes) {
          null => const Padding(
              padding: EdgeInsets.all(AppSpacing.l),
              child: Center(child: CircularProgressIndicator()),
            ),
          [] => Padding(
              padding: margin,
              child: const AppEmptyState(
                icon: Icons.restaurant_menu_rounded,
                title: 'Tu n\'as encore publié aucune recette.',
              ),
            ),
          final recipes => _list(recipes),
        },
      ],
    );
  }

  /// Cartes côte à côte, construites au fil du défilement : le compte officiel
  /// en a des centaines.
  Widget _list(List<RecipePreview> recipes) {
    return SizedBox(
      height: _PublishedRecipeCard.heightFor(context),
      child: ClipRect(
        clipper: const _SideClipper(),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          padding: EdgeInsets.symmetric(horizontal: widget.sideMargin),
          itemCount: recipes.length,
          separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.m),
          itemBuilder: (context, i) => _PublishedRecipeCard(
            recipe: recipes[i],
            deleting: _deleting.contains(recipes[i].recipeId),
            onDelete: () => _delete(recipes[i]),
          ),
        ),
      ),
    );
  }
}

/// Coupe les cartes à gauche et à droite, là où la liste ne répond plus, mais
/// laisse leur ombre dépasser en haut et en bas.
class _SideClipper extends CustomClipper<Rect> {
  const _SideClipper();

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(0, -AppSpacing.m, size.width, size.height + AppSpacing.m);

  @override
  bool shouldReclip(_SideClipper oldClipper) => false;
}

/// Recette publiée : photo, titre et suppression.
class _PublishedRecipeCard extends StatelessWidget {
  const _PublishedRecipeCard({
    required this.recipe,
    required this.deleting,
    required this.onDelete,
  });

  final RecipePreview recipe;
  final bool deleting;
  final VoidCallback onDelete;

  static const double _photoHeight = 120;

  /// Photo et deux lignes de titre, à la taille de texte de l'appareil.
  static double heightFor(BuildContext context) {
    final title = AppTextStyles.bodyStrong;
    final line =
        MediaQuery.textScalerOf(context).scale(title.fontSize!) * title.height!;
    return _photoHeight + 2 * AppSpacing.m + 2 * line.ceilToDouble();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 180,
      child: AppCard(
        padding: EdgeInsets.zero,
        onTap: () => Navigator.pushNamed(context, '/recipe',
            arguments: {'id': recipe.recipeId, 'title': recipe.title}),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: _photoHeight,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CoverNetworkImage(imageUrl: recipeImageUrl(recipe.photo)),
                  Positioned(
                    top: AppSpacing.xs,
                    right: AppSpacing.xs,
                    child: AppIconButton(
                      icon: Icons.delete_outline,
                      tooltip: 'Supprimer',
                      color: AppColors.error,
                      background: Colors.white,
                      busy: deleting,
                      onPressed: onDelete,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.m),
              child: Text(
                recipe.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.bodyStrong,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
