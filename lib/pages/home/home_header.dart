import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/recipe_filters.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
import '../../utils/responsive.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_search_field.dart';
import 'sort_button.dart';

/// Haut de l'accueil, toujours visible : le bonjour, puis la recherche et ses
/// boutons, à côté s'il y a la place et dessous sinon.
class HomeHeader extends StatelessWidget {
  const HomeHeader({super.key, required this.greeting, required this.tools});

  final String greeting;
  final Widget tools;

  static const double _toolsWidth = 482;

  /// Téléphone couché : la hauteur manque, surtout avec le clavier ouvert.
  static const double _shortScreen = 500;

  @override
  Widget build(BuildContext context) {
    final short = MediaQuery.sizeOf(context).height < _shortScreen;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final sideBySide = width >= (short ? 600 : 800);
        final title = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(greeting, style: AppTextStyles.pageTitle),
            ),
            Text(
                isDesktop(context)
                    ? 'Mangez sainement, naturellement'
                    : _today(),
                style: AppTextStyles.detail),
          ],
        );
        if (sideBySide) {
          return Row(
            children: [
              Expanded(child: title),
              const SizedBox(width: AppSpacing.xl),
              SizedBox(width: math.min(_toolsWidth, width * 0.6), child: tools),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [title, const SizedBox(height: AppSpacing.l), tools],
        );
      },
    );
  }

  /// « Samedi 12 déc. »
  static String _today() {
    final now = DateTime.now();
    const days = [
      'Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', //
      'Dimanche',
    ];
    const months = [
      'jan.', 'fév.', 'mar.', 'avr.', 'mai', 'juin', //
      'juil.', 'août', 'sep.', 'oct.', 'nov.', 'déc.',
    ];
    return '${days[now.weekday - 1]} ${now.day} ${months[now.month - 1]}';
  }
}

/// Recherche, filtres, tri et publication.
class HomeTools extends StatelessWidget {
  const HomeTools({
    super.key,
    required this.searchController,
    required this.searching,
    required this.onSearch,
    required this.onClearSearch,
    required this.activeFilters,
    required this.onOpenFilters,
    required this.sortMode,
    required this.hasGoal,
    required this.showSortLabel,
    required this.onSort,
    this.onPublish,
  });

  final TextEditingController searchController;
  final bool searching;
  final ValueChanged<String> onSearch;
  final VoidCallback onClearSearch;

  /// Nombre de filtres en cours, affiché sur le bouton.
  final int activeFilters;
  final VoidCallback onOpenFilters;
  final RecipeSortMode sortMode;
  final bool hasGoal;
  final bool showSortLabel;
  final ValueChanged<RecipeSortMode> onSort;

  /// `null` : la publication n'est pas proposée.
  final VoidCallback? onPublish;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: AppSearchField(
            controller: searchController,
            hint: 'Rechercher une recette…',
            onChanged: onSearch,
            onClear: searching ? onClearSearch : null,
          ),
        ),
        const SizedBox(width: AppSpacing.s),
        _filterButton(),
        const SizedBox(width: AppSpacing.s),
        SortButton(
          mode: sortMode,
          hasGoal: hasGoal,
          showLabel: showSortLabel,
          onSelected: onSort,
        ),
        if (onPublish case final onPublish?) ...[
          const SizedBox(width: AppSpacing.s),
          AppIconButton.primary(
            icon: Icons.add_rounded,
            tooltip: 'Publier une recette',
            onPressed: onPublish,
          ),
        ],
      ],
    );
  }

  Widget _filterButton() {
    final active = activeFilters > 0;
    return Badge(
      isLabelVisible: active,
      label: Text('$activeFilters'),
      textStyle: AppTextStyles.label,
      textColor: AppColors.text,
      backgroundColor: AppColors.orange,
      largeSize: 20,
      offset: const Offset(4, -4),
      child: AppIconButton(
        icon: Icons.tune_rounded,
        tooltip: 'Ouvrir les filtres',
        color: active ? Colors.white : AppColors.green,
        background: active ? AppColors.green : Colors.white,
        onPressed: onOpenFilters,
      ),
    );
  }
}
