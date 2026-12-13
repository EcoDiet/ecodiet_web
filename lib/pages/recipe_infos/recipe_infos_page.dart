import 'dart:async';

import 'package:flutter/material.dart';

import '../../rules/goal_fit.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
import '../../utils/recipe_image.dart';
import '../../utils/responsive.dart';
import '../../utils/text_labels.dart' show notSavedMessage;
import '../../widgets/account/folder_dialogs.dart';
import '../../widgets/account/goal_picker.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_empty_state.dart';
import '../../widgets/app_message.dart';
import '../../widgets/recipe/recipe_photo.dart';
import 'carbon_footprint_card.dart';
import 'folder_sheet.dart';
import 'goal_fit_card.dart';
import 'health_score_card.dart';
import 'micronutrient_card.dart';
import 'recipe_content.dart';
import 'recipe_infos_controller.dart';
import 'recipe_infos_widgets.dart';
import 'reviews_section.dart';

/// Fiche complète d'une recette.
class RecipeInfosPage extends StatefulWidget {
  const RecipeInfosPage({super.key, this.id, this.dishType, this.controller});

  final String? id;

  /// Type de plat donné par la carte d'où l'on vient.
  final String? dishType;

  /// Injectable pour les tests ; sinon créé et libéré par la page.
  final RecipeInfosController? controller;

  @override
  State<RecipeInfosPage> createState() => _RecipeInfosPageState();
}

class _RecipeInfosPageState extends State<RecipeInfosPage> {
  late final RecipeInfosController _c = widget.controller ??
      RecipeInfosController(recipeId: widget.id, fallbackType: widget.dishType);

  static const double _maxWidth = 900;
  static const double _photoHeight = 260;

  /// Garde les avis et le commentaire en cours quand l'appareil est tourné :
  /// la fiche passe alors de la mise en page téléphone à celle d'ordinateur.
  final _reviewsKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _c.addListener(_onChanged);
    _c.load();
  }

  /// Appelé aussi quand la fiche revient à l'écran, après « Se connecter ».
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ModalRoute.isCurrentOf(context) ?? true) {
      unawaited(_c.refreshAccount());
    }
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

  void _back() => Navigator.pop(context);

  Future<void> _toggleFavorite() async {
    // Pris avant l'envoi : un refus se dit même après « Retour ».
    final say = appMessenger(context);
    if (!_c.isLoggedIn) {
      return say('Connecte-toi pour enregistrer tes favoris.');
    }
    if (!await _c.toggleFavorite()) say(notSavedMessage);
  }

  Future<void> _addToFolder() async {
    final say = appMessenger(context);
    final choice = await showFolderSheet(context, _c.folders);
    if (choice == null || !mounted) return;
    final folder = choice.folder;
    if (folder == null) return _createFolder();
    final added = await _c.addToFolder(folder);
    say(added ? 'Ajouté à "${folder.label}"' : _notAdded);
  }

  static const _notAdded = 'Erreur lors de l\'ajout';

  Future<void> _createFolder() async {
    final say = appMessenger(context);
    await showFolderDialog(
      context,
      title: 'Nouveau dossier',
      confirmLabel: 'Créer',
      onSubmit: (input) async {
        if (!_c.isLoggedIn) return 'Connecte-toi pour créer un dossier.';
        final result =
            await _c.createFolder(input.label, input.color.toARGB32());
        if (result == FolderCreation.refused) return notSavedMessage;
        if (result == FolderCreation.recipeNotAdded) say(_notAdded);
        return null;
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final desktop = isDesktop(context);
    final content = _c.content;
    return Scaffold(
      backgroundColor: AppColors.beige,
      body: content != null && !_c.isLoading
          ? (desktop ? _desktopLayout(content) : _mobileLayout(content))
          : _withBackButton(_c.isLoading
              ? const Center(child: CircularProgressIndicator())
              : _unavailable()),
    );
  }

  /// L'API ne dit pas si la recette n'existe plus ou si la lecture a échoué.
  Widget _unavailable() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.l),
        child: AppEmptyState(
          icon: Icons.cloud_off_rounded,
          title: 'Recette indisponible',
          message: 'Vérifie ta connexion. La recette a peut-être aussi été '
              'retirée par son auteur.',
          onRetry: _c.load,
        ),
      ),
    );
  }

  /// « Retour » en haut, puis [child] sur le reste de la page.
  Widget _withBackButton(Widget child) {
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxWidth),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.all(AppSpacing.s),
                child: AppButton.quiet(
                    label: 'Retour', icon: Icons.arrow_back, onPressed: _back),
              ),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }

  Widget _mobileLayout(RecipeContent content) {
    return CustomScrollView(
      slivers: [
        RecipePhotoBar(
          title: content.title,
          photo: content.photo,
          isFavorite: _c.isFavorite,
          onBack: _back,
          onToggleFavorite: _toggleFavorite,
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
              AppSpacing.l, AppSpacing.xl, AppSpacing.l, AppSpacing.xxl),
          sliver: SliverToBoxAdapter(
            child: _parts([
              RecipeHeading(content),
              _scores(content),
              if (RecipeTags.hasAny(content)) RecipeTags(content),
              ..._recipe(content),
              _actions(),
              _reviews(content),
            ]),
          ),
        ),
      ],
    );
  }

  /// La recette elle-même à gauche ; titre, scores et actions à droite. Les
  /// avis prennent toute la largeur en dessous.
  Widget _desktopLayout(RecipeContent content) {
    return _withBackButton(SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.xl, AppSpacing.s, AppSpacing.xl, AppSpacing.xxl),
      child: _parts([
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.xl,
          children: [
            Expanded(
              flex: 5,
              child: _parts([
                ClipRRect(
                  borderRadius: AppRadius.card,
                  child: SizedBox(
                    height: _photoHeight,
                    child: RecipePhoto(
                        imageUrl: recipeImageUrl(content.photo), leafSize: 72),
                  ),
                ),
                if (RecipeTags.hasAny(content)) RecipeTags(content, wrap: true),
                ..._recipe(content),
              ]),
            ),
            Expanded(
              flex: 4,
              child: _parts([
                RecipeHeading(content, noCategory: 'Détail de la recette'),
                _scores(content),
                _actions(),
              ]),
            ),
          ],
        ),
        _reviews(content),
      ]),
    ));
  }

  /// Parties les unes sous les autres, bien séparées.
  Widget _parts(List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.xl,
      children: children,
    );
  }

  Widget _scores(RecipeContent content) {
    final (nutrition, portions) = (content.nutrition, content.portions);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.m,
      children: [
        RecipeStats(content),
        CarbonFootprintCard(carbon: content.carbon),
        HealthScoreCard(nutrition: nutrition, portions: portions),
        MicronutrientCard(nutrition: nutrition, portions: portions),
        if (_c.canSetGoal)
          ValueListenableBuilder(
            valueListenable: currentGoal,
            builder: (context, goal, _) => GoalFitCard(
              goal: goal,
              onChoose: () => chooseGoal(context),
              nutrition: nutrition,
              portions: portions,
              carbon: content.carbon,
              inSeason: content.inSeason,
            ),
          ),
      ],
    );
  }

  /// Ingrédients, équipements et étapes ; rien à la place d'une liste vide.
  List<Widget> _recipe(RecipeContent content) => [
        if (content.ingredients.isNotEmpty || content.utensils.isNotEmpty)
          RecipeIngredientsCard(content),
        if (content.steps.isNotEmpty) RecipeStepsCard(content),
      ];

  Widget _actions() {
    return RecipeActions(
      isFavorite: _c.isFavorite,
      onToggleFavorite: _toggleFavorite,
      onAddToFolder: _addToFolder,
    );
  }

  Widget _reviews(RecipeContent content) {
    return RecipeReviewsSection(
        key: _reviewsKey,
        recipeId: content.id,
        authorId: content.details.authorId);
  }
}
