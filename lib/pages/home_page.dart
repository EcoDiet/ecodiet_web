import 'dart:async';
import 'package:flutter/material.dart';
import '../utils/responsive.dart';
import 'all_recipes_page.dart';
import 'home/filter_panel.dart';
import 'home/home_controller.dart';
import '../models/home_models.dart';
import 'home/quiz_card.dart';
import 'home/recipe_card.dart';
import 'profile/public_profile_editor.dart';
import 'taste/taste_entry.dart';
import '../services/taste_recommendation.dart' show topIngredients;
import '../services/ecodiet_api.dart';
import '../services/review_service.dart';

export '../models/home_models.dart';
import '../utils/app_colors.dart';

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

  /// Titre « Nos recettes » : on y remonte en changeant de page.
  final GlobalKey _recipesTitleKey = GlobalKey();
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
    _openMobileFiltersSheet();
  }

  Future<void> _openTasteSwipe() async {
    final saved = await openTasteSwipe(context);
    if (saved && mounted) await _c.load();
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
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              _c.loadWarning!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF7A2E2E), fontSize: 15),
            ),
          ),
        ),
      );
    }

    final desktop = isDesktop(context);

    final hPad = desktop ? 32.0 : 16.0;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.beige,
      endDrawer: desktop
          ? Drawer(
              width: 430,
              backgroundColor: Colors.white,
              shape: const RoundedRectangleBorder(
                borderRadius:
                    BorderRadius.horizontal(left: Radius.circular(24)),
              ),
              child: SafeArea(
                child: DesktopFilterDrawerContent(
                  initialFilters: _c.filters,
                  ingredientOptions: _c.ingredientOptions,
                  utensilOptions: _c.utensilOptions,
                  dietOptions: _c.dietOptions,
                  allergenOptions: _c.allergenOptions,
                  countFor: _c.countMatching,
                  onApply: (filters) {
                    _c.applyFilters(filters);
                    Navigator.of(context).maybePop();
                  },
                ),
              ),
            )
          : null,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header fixe (ne scrolle pas)
                Padding(
                  padding:
                      EdgeInsets.fromLTRB(hPad, desktop ? 32 : 16, hPad, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildHeader(context, desktop),
                      const SizedBox(height: 16),
                      if (!desktop) ...[
                        _buildMobileSearchBar(),
                        const SizedBox(height: 20),
                      ],
                    ],
                  ),
                ),

                // Contenu scrollable
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () => _c.load(forceRefresh: true),
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 32),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Invitation au swipe de goûts (tant qu'aucun profil)
                          if (!_c.hasTasteProfile &&
                              _c.searchQuery.isEmpty &&
                              !_c.hasActiveFilters &&
                              !_c.isSorted) ...[
                            TastePromptCard(onStart: _openTasteSwipe),
                            const SizedBox(height: 24),
                          ],

                          // Message "aucun résultat" si recherche active
                          if ((_c.searchQuery.isNotEmpty ||
                                  _c.hasActiveFilters) &&
                              _c.recommendedRecipes.isEmpty &&
                              _c.visibleRecipes.isEmpty) ...[
                            const SizedBox(height: 48),
                            Center(
                              child: Column(
                                children: [
                                  Icon(Icons.search_off,
                                      size: 48, color: Colors.grey[300]),
                                  const SizedBox(height: 12),
                                  Text(
                                    _c.searchQuery.isNotEmpty
                                        ? 'Aucune recette trouvée pour "${_c.searchQuery}" avec ces filtres.'
                                        : 'Aucune recette ne correspond aux filtres sélectionnés.',
                                    style: TextStyle(
                                        color: Colors.grey[500], fontSize: 14),
                                  ),
                                ],
                              ),
                            ),
                          ],

                          if (_c.recommendationsUnavailable) ...[
                            const Text(
                              'Recommandations indisponibles : tes allergies '
                              'n\'ont pas pu être chargées.',
                              style: TextStyle(
                                  fontSize: 13, color: AppColors.muted),
                            ),
                            const SizedBox(height: 24),
                          ],

                          // Section "Juste pour vous"
                          if (_c.recommendedRecipes.isNotEmpty) ...[
                            _buildSectionTitle(
                              'Juste pour toi',
                              icon: Icons.star_rounded,
                              extraAction: _c.hasTasteProfile
                                  ? TextButton.icon(
                                      onPressed: _openTasteSwipe,
                                      icon: const Icon(Icons.swipe_rounded,
                                          size: 16),
                                      label: const Text(
                                        'Affiner',
                                        style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600),
                                      ),
                                      style: TextButton.styleFrom(
                                        foregroundColor: AppColors.green,
                                        minimumSize: const Size(44, 36),
                                      ),
                                    )
                                  : null,
                              onViewAll: () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) => AllRecipesPage(
                                    title: 'Juste pour toi',
                                    recipes: _c.recommendedRecipes,
                                  ),
                                ),
                              ),
                            ),
                            if (_c.ingredientPreferences.isNotEmpty)
                              _buildTasteLine(),
                            const SizedBox(height: 12),
                            if (desktop)
                              _buildRecipeGrid(context, _c.recommendedRecipes)
                            else
                              SizedBox(
                                height: 220,
                                child: ListView.builder(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: _c.recommendedRecipes.length,
                                  itemBuilder: (context, index) {
                                    final recipe = _c.recommendedRecipes[index];
                                    return Padding(
                                      key: ValueKey(recipe.id),
                                      padding: const EdgeInsets.only(right: 12),
                                      child: RecipeCard(recipe: recipe),
                                    );
                                  },
                                ),
                              ),
                            const SizedBox(height: 24),
                          ],

                          // Section "Nos recettes"
                          if (_c.visibleRecipes.isNotEmpty) ...[
                            KeyedSubtree(
                              key: _recipesTitleKey,
                              child: _buildSectionTitle(
                                'Nos recettes (${_c.filteredRecipeCount})',
                                icon: Icons.restaurant_rounded,
                                showViewAll: false,
                                extraAction:
                                    _c.isSorted ? _buildActiveSortPill() : null,
                              ),
                            ),
                            const SizedBox(height: 12),
                            // Grille verticale, une colonne sur téléphone.
                            _buildRecipeGrid(context, _c.visibleRecipes),
                            const SizedBox(height: 12),
                            _buildRecipePagination(),
                            const SizedBox(height: 24),
                          ],

                          // Section "Teste tes connaissances"
                          if (_c.quizzes.isNotEmpty &&
                              _c.searchQuery.isEmpty &&
                              !_c.hasActiveFilters) ...[
                            _buildSectionTitle('Teste tes connaissances',
                                showViewAll: false,
                                icon: Icons.psychology_rounded),
                            const SizedBox(height: 12),
                            if (desktop)
                              Wrap(
                                spacing: 12,
                                runSpacing: 12,
                                children: _c.quizzes
                                    .map((quiz) => SizedBox(
                                          key: ValueKey(quiz.id),
                                          width: 340,
                                          child: QuizCard(
                                              quiz: quiz, desktop: true),
                                        ))
                                    .toList(),
                              )
                            else
                              ..._c.quizzes.map((quiz) => Padding(
                                    key: ValueKey(quiz.id),
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: QuizCard(quiz: quiz),
                                  )),
                          ],
                        ],
                      ),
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

  Widget _buildHeader(BuildContext context, bool desktop) {
    if (desktop) {
      return Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _c.greeting,
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  color: AppColors.green,
                ),
              ),
              const Text(
                'Mangez sainement, naturellement',
                style: TextStyle(fontSize: 14, color: Colors.grey),
              ),
            ],
          ),
          const Spacer(),
          SizedBox(
            width: _canPublish ? 482 : 430,
            child: Row(
              children: [
                Expanded(
                  child: _buildSearchField(onChanged: _onSearchChanged),
                ),
                const SizedBox(width: 8),
                _buildFilterButton(),
                const SizedBox(width: 8),
                _buildSortButton(showLabel: true),
                if (_canPublish) ...[
                  const SizedBox(width: 8),
                  _buildPublishButton(),
                ],
              ],
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _c.greeting,
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.bold,
            color: AppColors.text,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          _getFormattedDate(),
          style: const TextStyle(
            fontSize: 14,
            color: Colors.grey,
            fontWeight: FontWeight.w400,
          ),
        ),
      ],
    );
  }

  String _getFormattedDate() {
    final now = DateTime.now();
    const days = [
      'Lundi',
      'Mardi',
      'Mercredi',
      'Jeudi',
      'Vendredi',
      'Samedi',
      'Dimanche'
    ];
    const months = [
      'jan.',
      'fév.',
      'mar.',
      'avr.',
      'mai',
      'juin',
      'juil.',
      'août',
      'sep.',
      'oct.',
      'nov.',
      'déc.'
    ];
    return '${days[now.weekday - 1]} ${now.day} ${months[now.month - 1]}';
  }

  Widget _buildMobileSearchBar() {
    return Row(
      children: [
        Expanded(
          child: _buildSearchField(onChanged: _onSearchChanged),
        ),
        const SizedBox(width: 8),
        _buildFilterButton(),
        const SizedBox(width: 8),
        _buildSortButton(),
        if (_canPublish) ...[
          const SizedBox(width: 8),
          _buildPublishButton(),
        ],
      ],
    );
  }

  /// Publier une recette : comptes Supabase et personne connectée seulement.
  bool get _canPublish => EcoDietApi().recipePublisher != null;

  Widget _buildPublishButton() {
    return Tooltip(
      message: 'Publier une recette',
      child: Material(
        color: AppColors.green,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: _openPublish,
          borderRadius: BorderRadius.circular(10),
          child: const SizedBox(
            width: 44,
            height: 44,
            child: Icon(Icons.add_rounded, color: Colors.white),
          ),
        ),
      ),
    );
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

  Widget _buildSearchField({required ValueChanged<String> onChanged}) {
    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: TextField(
        controller: _searchController,
        onChanged: onChanged,
        decoration: InputDecoration(
          hintText: 'Rechercher une recette…',
          hintStyle: TextStyle(fontSize: 13, color: Colors.grey[400]),
          prefixIcon: Icon(Icons.search, size: 20, color: Colors.grey[400]),
          suffixIcon: _c.searchQuery.isNotEmpty
              ? IconButton(
                  icon: Icon(Icons.close, size: 16, color: Colors.grey[400]),
                  onPressed: () {
                    _debounceTimer?.cancel();
                    _searchController.clear();
                    _c.setSearchQuery('');
                  },
                )
              : null,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
        ),
      ),
    );
  }

  Widget _buildFilterButton() {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Semantics(
          button: true,
          label: 'Ouvrir les filtres',
          child: Material(
            color: _c.hasActiveFilters ? AppColors.green : Colors.white,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              onTap: _openFilters,
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 44,
                height: 44,
                child: Icon(
                  Icons.tune_rounded,
                  color: _c.hasActiveFilters ? Colors.white : AppColors.green,
                ),
              ),
            ),
          ),
        ),
        if (_c.activeFiltersCount > 0)
          Positioned(
            top: -4,
            right: -4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFF39A5A),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${_c.activeFiltersCount}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// Bouton « Trier » : icône seule sur téléphone ; sur ordinateur, le tri
  /// choisi s'y affiche. Le menu est une carte « Trier par » avec une icône
  /// par choix.
  Widget _buildSortButton({bool showLabel = false}) {
    const green = AppColors.green;
    final mode = _c.sortMode;
    final sorted = _c.isSorted;
    final modes = sortMenuModes
        // Le tri par objectif demande d'en avoir choisi un.
        .where((m) => m != RecipeSortMode.objectif || _c.goal != null);
    return PopupMenuButton<RecipeSortMode>(
      tooltip: 'Trier les recettes',
      initialValue: mode,
      onSelected: _setSort,
      position: PopupMenuPosition.under,
      offset: const Offset(0, 6),
      color: Colors.white,
      surfaceTintColor: Colors.white,
      elevation: 6,
      shadowColor: Colors.black26,
      menuPadding: const EdgeInsets.symmetric(vertical: 6),
      constraints: const BoxConstraints(minWidth: 250, maxWidth: 280),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      itemBuilder: (context) => [
        const PopupMenuItem<RecipeSortMode>(
          enabled: false,
          height: 30,
          padding: EdgeInsets.fromLTRB(18, 4, 18, 2),
          child: Text(
            'Trier par',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.mutedOlive,
            ),
          ),
        ),
        for (final m in modes)
          PopupMenuItem<RecipeSortMode>(
            value: m,
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: m == mode ? AppColors.greenSurface : null,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(m.icon,
                      size: 18,
                      color: m == mode ? green : AppColors.mutedOlive),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      m.label,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight:
                            m == mode ? FontWeight.w600 : FontWeight.w400,
                        color: m == mode ? AppColors.deepGreen : AppColors.text,
                      ),
                    ),
                  ),
                  if (m == mode)
                    const Icon(Icons.check_rounded, size: 18, color: green),
                ],
              ),
            ),
          ),
      ],
      child: Material(
        color: sorted ? green : Colors.white,
        borderRadius: BorderRadius.circular(10),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 44, maxWidth: 160),
          child: SizedBox(
            height: 44,
            child: Padding(
              padding: EdgeInsets.symmetric(
                  horizontal: sorted && showLabel ? 12 : 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.sort_rounded,
                      size: 22, color: sorted ? Colors.white : green),
                  if (sorted && showLabel) ...[
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        mode.shortLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// « Plus rapides × » à côté de « Nos recettes » : rappelle le tri en
  /// cours et revient à « Pertinence » d'un clic.
  Widget _buildActiveSortPill() {
    final label = _c.sortMode.shortLabel;
    return Semantics(
      container: true,
      button: true,
      label: 'Trié par $label. Revenir au tri par pertinence',
      excludeSemantics: true,
      child: Material(
        color: AppColors.greenSurface,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () => _setSort(RecipeSortMode.pertinence),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.deepGreen,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.close_rounded,
                    size: 15, color: AppColors.deepGreen),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openMobileFiltersSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return FractionallySizedBox(
          heightFactor: 0.9,
          child: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SafeArea(
              top: false,
              child: MobileFilterSheetContent(
                initialFilters: _c.filters,
                ingredientOptions: _c.ingredientOptions,
                utensilOptions: _c.utensilOptions,
                dietOptions: _c.dietOptions,
                allergenOptions: _c.allergenOptions,
                countFor: _c.countMatching,
                onApply: (filters) {
                  _c.applyFilters(filters);
                  Navigator.of(context).maybePop();
                },
              ),
            ),
          ),
        );
      },
    );
  }

  /// « Selon vos goûts : Lentilles 67 % · Lait de coco 50 % ».
  Widget _buildTasteLine() {
    final top = topIngredients(_c.ingredientPreferences, count: 3)
        .map((p) => '${p.label} ${p.percent} %')
        .join(' · ');
    if (top.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        'Selon tes goûts : $top',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 13, color: AppColors.muted),
      ),
    );
  }

  Widget _buildRecipeGrid(
      BuildContext context, List<RecipeDisplayModel> recipes) {
    final width = MediaQuery.of(context).size.width;
    // Une colonne sur téléphone : à deux, les badges des cartes se
    // chevauchent et les titres sont coupés.
    final crossAxisCount = width >= 1100
        ? 4
        : width >= 850
            ? 3
            : width >= 560
                ? 2
                : 1;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        mainAxisExtent: 240,
      ),
      itemCount: recipes.length,
      itemBuilder: (_, i) {
        final recipe = recipes[i];
        return KeyedSubtree(
          key: ValueKey(recipe.id),
          child: RecipeCard(
            recipe: recipe,
            fillWidth: true,
          ),
        );
      },
    );
  }

  /// Change le tri puis remonte en haut de la page : la liste triée y
  /// commence (ou, revenu à « Pertinence », les suggestions).
  void _setSort(RecipeSortMode mode) {
    _c.setSortMode(mode);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final titleContext = _recipesTitleKey.currentContext;
      if (titleContext == null || !titleContext.mounted) return;
      Scrollable.of(titleContext).position.animateTo(0,
          duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    });
  }

  /// Change de page puis remonte au titre « Nos recettes » : sinon, en bas
  /// de la grille, on arriverait à la fin de la page suivante.
  void _goToPage(int page) {
    _c.goToPage(page);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final titleContext = _recipesTitleKey.currentContext;
      if (titleContext == null || !titleContext.mounted) return;
      Scrollable.ensureVisible(titleContext,
          duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    });
  }

  Widget _buildRecipePagination() {
    final canGoPrevious = _c.canGoPrevious;
    final canGoNext = _c.canGoNext;

    // Réduite au besoin pour tenir sur les écrans étroits.
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          OutlinedButton.icon(
            onPressed:
                canGoPrevious ? () => _goToPage(_c.recipePage - 1) : null,
            icon: const Icon(Icons.chevron_left_rounded),
            label: const Text('Précédent'),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Text(
              'Page ${_c.recipePage + 1} / ${_c.totalRecipePages}',
              style: const TextStyle(
                color: AppColors.text,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          OutlinedButton.icon(
            onPressed: canGoNext ? () => _goToPage(_c.recipePage + 1) : null,
            icon: const Icon(Icons.chevron_right_rounded),
            label: const Text('Suivant'),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title,
      {bool showViewAll = true,
      IconData? icon,
      VoidCallback? onViewAll,
      Widget? extraAction}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: AppColors.green),
              const SizedBox(width: 8),
            ],
            Text(
              title,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppColors.text,
                letterSpacing: -0.3,
              ),
            ),
          ],
        ),
        const Spacer(),
        if (extraAction != null) extraAction,
        if (showViewAll && onViewAll != null)
          TextButton(
            onPressed: onViewAll,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.green,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text(
              'Voir tout',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
      ],
    );
  }
}
