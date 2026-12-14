import 'package:flutter/material.dart';

import '../../models/recipe_display.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
import '../../utils/responsive.dart';
import '../../utils/text_labels.dart' show notSavedMessage;
import '../../widgets/app_message.dart';
import 'folder_controller.dart';
import 'folder_widgets.dart';

/// Recettes d'un dossier, ou favoris.
class FolderPage extends StatefulWidget {
  final String? id;
  final String? label;
  final Color? color;
  final bool showBackButton;

  /// Injectable pour les tests ; sinon créé à partir de [id].
  final FolderController? controller;

  const FolderPage({
    super.key,
    this.id,
    this.label,
    this.color,
    this.showBackButton = true,
    this.controller,
  });

  @override
  State<FolderPage> createState() => _FolderPageState();
}

class _FolderPageState extends State<FolderPage> {
  late final FolderController _c =
      widget.controller ?? FolderController(folderId: widget.id);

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

  /// Le message suivant prend la place des autres au lieu d'attendre son tour :
  /// « Annuler » vise toujours le dernier retrait.
  void _clearMessages() => ScaffoldMessenger.of(context).clearSnackBars();

  /// Envoi refusé : la liste est déjà revenue à l'état d'avant, on le dit.
  Future<void> _report(Future<bool> saving) async {
    if (await saving || !mounted) return;
    _clearMessages();
    showAppMessage(context, notSavedMessage);
  }

  /// Nombre de balayages de chaque recette. Refusée aussitôt (hors connexion),
  /// une recette revient avant d'avoir quitté l'écran : sans nouvelle clé, sa
  /// carte resterait balayée, donc invisible.
  final Map<String, int> _dismissals = {};

  void _dismiss(RecipeDisplayModel recipe) {
    _dismissals.update(recipe.id, (count) => count + 1, ifAbsent: () => 1);
    _report(_c.remove(recipe));
    _clearMessages();
    showAppMessage(
      context,
      '«\u202f${recipe.title}\u202f» retiré',
      actionLabel: 'Annuler',
      onAction: () => _report(_c.restore(recipe)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final desktop = isDesktop(context);
    final side = desktop ? AppSpacing.xxl : AppSpacing.l;
    return Scaffold(
      backgroundColor: AppColors.beige,
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: Column(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                      side, desktop ? AppSpacing.xl : AppSpacing.l, side, 0),
                  child: FolderHeader(
                    label: widget.label ?? 'Dossier',
                    color: widget.color ?? AppColors.orange,
                    isFavorites: _c.isFavorites,
                    recipeCount: _c.isLoading ? null : _c.recipes.length,
                    onBack: widget.showBackButton
                        ? () => Navigator.pop(context)
                        : null,
                  ),
                ),
                Expanded(
                  child: _content(
                    desktop: desktop,
                    padding: EdgeInsets.fromLTRB(
                        side, AppSpacing.l, side, AppSpacing.xxl),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _content({required bool desktop, required EdgeInsets padding}) {
    if (_c.isLoading) return const Center(child: CircularProgressIndicator());
    final recipes = _c.recipes;
    if (recipes.isEmpty) {
      return SingleChildScrollView(
        padding: padding,
        child: FolderEmptyState(isFavorites: _c.isFavorites),
      );
    }
    final height = FolderRecipeCard.height(context);
    if (desktop) {
      return GridView.builder(
        padding: padding,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: AppSpacing.m,
          mainAxisSpacing: AppSpacing.m,
          mainAxisExtent: height,
        ),
        itemCount: recipes.length,
        itemBuilder: (_, i) => FolderRecipeCard(
          recipe: recipes[i],
          onRemove: () => _report(_c.remove(recipes[i])),
        ),
      );
    }
    return ListView.builder(
      padding: padding,
      itemCount: recipes.length,
      itemBuilder: (_, i) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.m),
        child: SizedBox(
          height: height,
          child: DismissibleFolderCard(
            key: ValueKey((recipes[i].id, _dismissals[recipes[i].id])),
            recipe: recipes[i],
            onRemove: () => _dismiss(recipes[i]),
          ),
        ),
      ),
    );
  }
}
