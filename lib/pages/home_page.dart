import 'dart:async';
import 'package:flutter/material.dart';
import '../utils/responsive.dart';
import 'all_recipes_page.dart';
import 'home/filter_panel.dart';
import 'home/home_controller.dart';
import '../models/home_models.dart';
import 'home/home_header.dart';
import 'home/home_sections.dart';
import 'profile/public_profile_editor.dart';
import 'taste/taste_entry.dart';
import '../services/ecodiet_api.dart';
import '../services/review_service.dart';
import '../utils/app_colors.dart';
import '../utils/app_style.dart';
import '../widgets/app_empty_state.dart';

export '../models/home_models.dart';

class HomePage extends StatefulWidget {
  /// `controller` permet d'injecter un état préparé (tests) ; sinon la page
  /// crée le sien.
  final HomeController? controller;

  const HomePage({super.key, this.controller});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final HomeController _c = widget.controller ?? HomeController();
  late final bool _ownsController = widget.controller == null;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  /// Partie « Nos recettes » : on y remonte en changeant de page.
  final GlobalKey _recipesSectionKey = GlobalKey();
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    _c.addListener(_onControllerChanged);
    ReviewService.changes.addListener(_onReviewsChanged);
    _c.load();
  }

  /// Une note change la moyenne d'une carte : on recharge le catalogue, sans
  /// cache, pour le retour à l'accueil.
  void _onReviewsChanged() {
    if (!mounted) return;
    _c.load(forceRefresh: true);
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();
    _c.removeListener(_onControllerChanged);
    ReviewService.changes.removeListener(_onReviewsChanged);
    if (_ownsController) _c.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    if (mounted) setState(() {});
  }

  void _onSearchChanged(String value) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      if (mounted) _c.setSearchQuery(value);
    });
  }

  void _openFilters() {
    if (isDesktop(context)) {
      _scaffoldKey.currentState?.openEndDrawer();
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: AppRadius.sheet),
      ),
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.9,
        child: SafeArea(
          top: false,
          child: _filterPanel(close: () => Navigator.of(context).maybePop()),
        ),
      ),
    );
  }

  void _clearSearch() {
    _debounceTimer?.cancel();
    _searchController.clear();
    _c.setSearchQuery('');
  }

  void _viewAllRecommended() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => AllRecipesPage(
          title: 'Juste pour toi',
          recipes: _c.recommendedRecipes,
        ),
      ),
    );
  }

  Future<void> _openTasteSwipe() async {
    final saved = await openTasteSwipe(context);
    if (saved && mounted) await _c.load();
  }

  Future<void> _openPublish() async {
    if (!await ensurePublicProfile(context,
        reason:
            'Tes recettes seront signées de ton pseudo : choisis-le avant de publier.')) {
      return;
    }
    if (!mounted) return;
    await Navigator.pushNamed(context, '/publish');
    // Une recette publiée vide le cache de l'accueil : on recharge.
    if (mounted) await _c.load();
  }

  /// Change le tri puis remonte en haut de la page : la liste triée y
  /// commence (ou, revenu à « Pertinence », les suggestions).
  void _setSort(RecipeSortMode mode) {
    _c.setSortMode(mode);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final sectionContext = _recipesSectionKey.currentContext;
      if (sectionContext == null || !sectionContext.mounted) return;
      Scrollable.of(sectionContext).position.animateTo(0,
          duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    });
  }

  /// Change de page puis remonte au titre « Nos recettes » : sinon, en bas
  /// de la grille, on arriverait à la fin de la page suivante.
  void _goToPage(int page) {
    _c.goToPage(page);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final sectionContext = _recipesSectionKey.currentContext;
      if (sectionContext == null || !sectionContext.mounted) return;
      Scrollable.ensureVisible(sectionContext,
          duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_c.isLoading) {
      return Scaffold(
        body: Center(
          child: Semantics(
            label: 'Chargement en cours',
            child: const CircularProgressIndicator(),
          ),
        ),
      );
    }

    if (_c.loadWarning != null && !_c.hasRecipes) {
      return Scaffold(
        backgroundColor: AppColors.beige,
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.l),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppSizes.dialogWidth),
              child: AppEmptyState(
                icon: Icons.cloud_off_rounded,
                title: _c.loadWarning!,
                onRetry: () => _c.load(forceRefresh: true),
              ),
            ),
          ),
        ),
      );
    }

    final desktop = isDesktop(context);
    final side = desktop ? AppSpacing.xxl : AppSpacing.l;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.beige,
      endDrawer: desktop
          ? Drawer(
              width: 430,
              backgroundColor: Colors.white,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.horizontal(left: AppRadius.sheet),
              ),
              child: SafeArea(
                child: _filterPanel(
                  // Par le tiroir lui-même : après un changement de largeur,
                  // le navigateur ne sait plus qu'il est ouvert.
                  close: () => _scaffoldKey.currentState?.closeEndDrawer(),
                ),
              ),
            )
          : null,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Column(
              children: [
                // L'en-tête reste en place, le reste défile dessous.
                Padding(
                  padding: EdgeInsets.fromLTRB(side, side, side, AppSpacing.l),
                  child: HomeHeader(greeting: _c.greeting, tools: _tools()),
                ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () => _c.load(forceRefresh: true),
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
                      child: _content(side, desktop: desktop),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tools() {
    return HomeTools(
      searchController: _searchController,
      searching: _c.searchQuery.isNotEmpty,
      onSearch: _onSearchChanged,
      onClearSearch: _clearSearch,
      activeFilters: _c.activeFiltersCount,
      onOpenFilters: _openFilters,
      sortMode: _c.sortMode,
      hasGoal: _c.goal != null,
      showSortLabel: isDesktop(context),
      onSort: _setSort,
      // Comptes Supabase et personne connectée seulement.
      onPublish: EcoDietApi().recipePublisher == null ? null : _openPublish,
    );
  }

  Widget _filterPanel({required VoidCallback close}) {
    return FilterPanel(
      initialFilters: _c.filters,
      ingredientOptions: _c.ingredientOptions,
      utensilOptions: _c.utensilOptions,
      dietOptions: _c.dietOptions,
      allergenOptions: _c.allergenOptions,
      countFor: _c.countMatching,
      onApply: (filters) {
        _c.applyFilters(filters);
        close();
      },
      onClose: close,
    );
  }

  /// Les parties qui défilent, chacune séparée de la suivante.
  Widget _content(double side, {required bool desktop}) {
    final searching = _c.searchQuery.isNotEmpty;
    final narrowed = searching || _c.hasActiveFilters;
    final margin = EdgeInsets.symmetric(horizontal: side);
    final recommended = _c.recommendedRecipes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.xl,
      children: [
        // Invitation au swipe, tant qu'aucun goût n'est enregistré.
        if (!_c.hasTasteProfile && !narrowed && !_c.isSorted)
          Padding(
              padding: margin,
              child: TastePromptCard(onStart: _openTasteSwipe)),
        if (narrowed && _c.visibleRecipes.isEmpty)
          Padding(
            padding: margin,
            child: AppEmptyState(
              icon: Icons.search_off_rounded,
              title: searching
                  ? 'Aucune recette trouvée pour "${_c.searchQuery}" avec ces filtres.'
                  : 'Aucune recette ne correspond aux filtres sélectionnés.',
            ),
          ),
        if (_c.recommendationsUnavailable)
          Padding(
            padding: margin,
            child: Text(
              'Recommandations indisponibles : tes allergies '
              'n\'ont pas pu être chargées.',
              style: AppTextStyles.detail,
            ),
          ),
        if (recommended.isNotEmpty)
          RecommendedSection(
            recipes: recommended,
            preferences: _c.ingredientPreferences,
            sideMargin: side,
            compact: !desktop,
            onViewAll: _viewAllRecommended,
            onRefine: _c.hasTasteProfile ? _openTasteSwipe : null,
          ),
        if (_c.visibleRecipes.isNotEmpty)
          Padding(
            key: _recipesSectionKey,
            padding: margin,
            child: RecipesSection(
              recipes: _c.visibleRecipes,
              total: _c.filteredRecipeCount,
              page: _c.recipePage + 1,
              pageCount: _c.totalRecipePages,
              sortLabel: _c.isSorted ? _c.sortMode.shortLabel : null,
              onClearSort: () => _setSort(RecipeSortMode.relevance),
              onPrevious:
                  _c.canGoPrevious ? () => _goToPage(_c.recipePage - 1) : null,
              onNext: _c.canGoNext ? () => _goToPage(_c.recipePage + 1) : null,
            ),
          ),
        if (_c.quizzes.isNotEmpty && !narrowed)
          Padding(padding: margin, child: QuizSection(quizzes: _c.quizzes)),
      ],
    );
  }
}
