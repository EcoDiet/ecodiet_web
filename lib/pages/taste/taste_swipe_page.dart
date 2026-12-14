import 'package:flutter/material.dart';

import '../../models/recipe_display.dart';
import '../../models/taste_profile.dart';
import '../../rules/taste_logic.dart';
import '../../rules/taste_recommendation.dart';
import '../../services/ecodiet_api.dart';
import '../../services/taste_session.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_log.dart';
import '../../utils/app_style.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_empty_state.dart';
import 'taste_summary.dart';
import 'taste_swipe_deck.dart';

/// Page « Mes goûts » (route `/taste`), ouverte depuis l'accueil ou le
/// profil. Renvoie `true` à la fermeture si un profil a été enregistré.
class TasteSwipePage extends StatefulWidget {
  const TasteSwipePage({super.key});

  @override
  State<TasteSwipePage> createState() => _TasteSwipePageState();
}

class _TasteSwipePageState extends State<TasteSwipePage> {
  final EcoDietApi _api = EcoDietApi();
  List<RecipeDisplayModel>? _deck;
  List<RecipeDisplayModel> _catalog = const [];
  TasteProfile? _previous;
  TasteProfile? _profile;
  String? _error;
  int _deckGeneration = 0;
  int _superLikeCount = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _deck = null;
      _profile = null;
      _error = null;
    });
    try {
      final prefs = await _api.getUserPreferences();
      _previous = await _api.getTasteProfile();
      final session = await loadSwipeSession(
        _api,
        constraintsFromPreferences(prefs),
        alreadySwiped: {...?_previous?.votes.map((v) => v.recipeId)},
      );
      final deck = session.deck;
      if (!mounted) return;
      setState(() {
        _catalog = session.catalog;
        _deck = deck;
        _deckGeneration++;
        if (deck.isEmpty) _error = 'Aucune recette à proposer pour le moment.';
      });
    } catch (error, stack) {
      appLog.w('Erreur chargement des cartes du swipe',
          error: error, stackTrace: stack);
      if (!mounted) return;
      setState(() => _error = 'Impossible de charger les recettes. Réessaie.');
    }
  }

  Future<void> _onFinished(List<SwipeVote> votes) async {
    _superLikeCount =
        votes.where((v) => v.verdict == SwipeVerdict.superLike).length;
    final profile = await saveSwipeResult(_api, _catalog, votes,
        previous: _previous, source: 'swipe_page');
    if (!mounted) return;
    setState(() => _profile = profile);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.beige,
      appBar: AppBar(
        backgroundColor: AppColors.beige,
        scrolledUnderElevation: 0,
        // Sur iPhone et Mac, Flutter le centrerait.
        centerTitle: false,
        leadingWidth: AppBackButton.leadingWidth(context),
        leading: Center(
          child: AppBackButton(
              onPressed: () => Navigator.of(context).pop(_profile != null)),
        ),
        title: Text('Mes goûts', style: AppTextStyles.largeTitle),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.l, AppSpacing.xs, AppSpacing.l, AppSpacing.l),
              child: _buildBody(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_error case final error?) {
      return Align(
        alignment: Alignment.topCenter,
        child: SingleChildScrollView(
          child: AppEmptyState(

              // Lu sans erreur : il n'y a rien à proposer.
              icon: _deck == null
                  ? Icons.cloud_off_rounded
                  : Icons.restaurant_menu_rounded,
              title: error,
              onRetry: _load),
        ),
      );
    }
    final deck = _deck;
    if (deck == null) {
      return Center(
        child: Semantics(
          label: 'Chargement des recettes',
          child: const CircularProgressIndicator(),
        ),
      );
    }
    final profile = _profile;
    if (profile != null) {
      return Align(
        alignment: Alignment.topCenter,
        child: SingleChildScrollView(
          child: TasteSummary(
            profile: profile,
            ingredients: topIngredients(ingredientPreferences(
                profile.votes, {for (final r in _catalog) r.id: r})),
            note: superLikeNote(
              _superLikeCount,
              pending: profile.pendingFavoriteIds.isNotEmpty,
            ),
            primaryLabel: 'Voir mes recommandations',
            onPrimary: () => Navigator.of(context).pop(true),
            onRestart: _load,
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const TasteSwipeIntro(),
        const SizedBox(height: AppSpacing.l),
        Expanded(
          child: TasteSwipeDeck(
            key: ValueKey(_deckGeneration),
            deck: deck,
            onFinished: _onFinished,
          ),
        ),
      ],
    );
  }
}

/// Titre et consigne affichés au-dessus des cartes.
class TasteSwipeIntro extends StatelessWidget {
  const TasteSwipeIntro({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Qu\'est-ce qui te fait envie\u00a0?',
              style: AppTextStyles.sectionTitle),
        ),
        Text(
          'Glisse à droite si ça te tente, à gauche sinon. '
          'Le cœur ajoute la recette à tes favoris. '
          'Touche une carte pour voir la recette en détail.',
          style: AppTextStyles.detail,
        ),
      ],
    );
  }
}
