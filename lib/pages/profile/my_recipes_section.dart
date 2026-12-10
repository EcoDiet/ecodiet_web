import 'package:flutter/material.dart';

import '../../models/recette.dart';
import '../../services/ecodiet_api.dart';
import '../../services/recipe_publisher.dart';
import '../../widgets/cover_network_image.dart';
import '../home/home_controller.dart';
import 'public_profile_editor.dart';

const _green = Color(0xFF2F6B3F);

/// Texte de la boîte qui demande un pseudo avant de publier.
const _publishReason =
    'Tes recettes seront signées de ton pseudo : choisis-le avant de publier.';

/// « Mes recettes » sur le profil : les recettes publiées par la personne
/// connectée, pour les ouvrir ou les supprimer, et un bouton pour en publier.
/// N'apparaît pas sans compte Supabase.
class MyRecipesSection extends StatefulWidget {
  const MyRecipesSection({super.key});

  @override
  State<MyRecipesSection> createState() => _MyRecipesSectionState();
}

class _MyRecipesSectionState extends State<MyRecipesSection> {
  final _api = EcoDietApi();
  List<RecettePreview>? _recipes;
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

  Future<void> _delete(RecettePreview recipe) async {
    final publisher = _api.recipePublisher;
    if (publisher == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer cette recette\u00a0?'),
        content: Text(
            '« ${recipe.titre} » et sa photo seront supprimées pour tout le monde. '
            'C\'est définitif.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFC0392B)),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _deleting.add(recipe.recetteId));
    try {
      await publisher.delete(recetteId: recipe.recetteId, photo: recipe.photo);
      _api.invalidateCatalogCache();
      HomeController.invalidateCache();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Recette supprimée.')),
      );
      await _load();
    } on PublishException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _deleting.remove(recipe.recetteId));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_api.recipePublisher == null) return const SizedBox.shrink();
    final recipes = _recipes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text('Mes recettes',
                  style: TextStyle(
                      fontSize: 20, fontWeight: FontWeight.bold, color: _green)),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: _green),
              onPressed: _publish,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Publier'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (recipes == null)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (recipes.isEmpty)
          Text('Tu n\'as encore publié aucune recette.',
              style: TextStyle(color: Colors.grey[700]))
        else
          SizedBox(
            height: 190,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: recipes.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, i) => _card(recipes[i]),
            ),
          ),
      ],
    );
  }

  Widget _card(RecettePreview recipe) {
    final busy = _deleting.contains(recipe.recetteId);
    return SizedBox(
      width: 180,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.pushNamed(context, '/recipe',
              arguments: {'id': recipe.recetteId, 'title': recipe.titre}),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 120,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CoverNetworkImage(imageUrl: recetteImageUrl(recipe.photo)),
                    Positioned(
                      top: 4,
                      right: 4,
                      child: Material(
                        color: Colors.white.withValues(alpha: 0.9),
                        shape: const CircleBorder(),
                        child: IconButton(
                          tooltip: 'Supprimer',
                          visualDensity: VisualDensity.compact,
                          icon: busy
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.delete_outline,
                                  size: 18, color: Color(0xFFC0392B)),
                          onPressed: busy ? null : () => _delete(recipe),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  recipe.titre,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
