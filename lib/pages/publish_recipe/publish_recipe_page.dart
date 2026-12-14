import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../utils/app_colors.dart';
import '../../utils/app_log.dart';
import '../../utils/app_style.dart';
import '../../widgets/app_list_card.dart';
import '../../widgets/app_message.dart';
import '../../widgets/app_text_field.dart';
import 'ingredient_row.dart';
import 'live_scores_card.dart';
import 'publish_footer.dart';
import 'publish_recipe_controller.dart';
import 'publish_recipe_options.dart';
import 'publish_recipe_widgets.dart';
import 'recipe_preview_card.dart';

/// Largeur à partir de laquelle l'aperçu passe dans une colonne à gauche.
const _twoColumnsWidth = 900.0;

/// Formulaire « Nouvelle recette » : à gauche (en haut sur téléphone) un
/// aperçu de la carte telle qu'elle apparaîtra et les scores, recalculés à
/// chaque ingrédient avec le même calcul que le catalogue ; à droite le
/// formulaire ; en bas, ce qui manque encore et le bouton « Publier ».
class PublishRecipePage extends StatefulWidget {
  const PublishRecipePage({super.key, this.controller});

  /// Injectable pour les tests ; sinon créé et libéré par la page.
  final PublishRecipeController? controller;

  @override
  State<PublishRecipePage> createState() => _PublishRecipePageState();
}

class _PublishRecipePageState extends State<PublishRecipePage> {
  late final PublishRecipeController _c =
      widget.controller ?? PublishRecipeController();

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

  Future<void> _pickPhoto() async {
    try {
      // Le navigateur réduit la photo avant l'envoi : quelques centaines de Ko.
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 82,
      );
      if (file == null) return;
      _c.setPhoto(await file.readAsBytes());
    } catch (error, stack) {
      appLog.w('Photo de recette non lue', error: error, stackTrace: stack);
      _c.photoUnreadable();
    }
  }

  Future<void> _publish() async {
    final recipe = await _c.publish();
    if (recipe == null || !mounted) return;
    showAppMessage(context, 'Recette publiée\u00a0!');
    Navigator.pushReplacementNamed(context, '/recipe',
        arguments: {'id': recipe.id});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.beige,
      body: SafeArea(
        child: LayoutBuilder(builder: (context, constraints) {
          final wide = constraints.maxWidth >= _twoColumnsWidth;
          final hPad = wide ? AppSpacing.xl : AppSpacing.l;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PublishContentWidth(
                horizontalPadding: hPad,
                child: PublishHeader(
                  onBack: Navigator.canPop(context)
                      ? () => Navigator.maybePop(context)
                      : null,
                ),
              ),
              Expanded(child: wide ? _twoColumns(hPad) : _oneColumn(hPad)),
              PublishFooter(
                horizontalPadding: hPad,
                missing: _c.missing,
                tried: _c.tried,
                isSending: _c.isSending,
                error: _c.error,
                onPublish: _publish,
              ),
            ],
          );
        }),
      ),
    );
  }

  /// Ordinateur : l'aperçu reste en place pendant qu'on remplit le formulaire.
  Widget _twoColumns(double hPad) {
    return PublishContentWidth(
      horizontalPadding: hPad,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 340,
            // Au clavier, toute la colonne avant le formulaire, même si le
            // bouton de la photo est plus bas que le titre.
            child: FocusTraversalGroup(
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: AppSpacing.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _preview(),
                    const SizedBox(height: AppSpacing.m),
                    _scores(),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xl),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: AppSpacing.xl),
              child: _form(scoresInside: false),
            ),
          ),
        ],
      ),
    );
  }

  /// Téléphone : tout se suit, les scores juste sous les ingrédients.
  Widget _oneColumn(double hPad) {
    return ListView(
      padding: EdgeInsets.fromLTRB(hPad, 0, hPad, AppSpacing.xl),
      children: [
        _preview(),
        const SizedBox(height: AppSpacing.m),
        _form(scoresInside: true),
      ],
    );
  }

  Widget _preview() => RecipePreviewCard(
        title: _c.title,
        pseudo: _c.pseudo,
        durationMinutes: _c.durationMinutes,
        portions: _c.portions,
        photo: _c.photo,
        photoMissing: _c.tried,
        onPickPhoto: _c.isSending ? null : _pickPhoto,
      );

  Widget _scores({bool embedded = false}) {
    final month = DateTime.now().month;
    return LiveScoresCard(
      scores: _c.scoresFor(month),
      hasIngredients: _c.lines.isNotEmpty,
      portions: _c.portions,
      month: month,
      embedded: embedded,
    );
  }

  Widget _form({required bool scoresInside}) {
    final sections = [
      _titleFields(),
      _typeFields(),
      [
        ..._ingredientFields(),
        if (scoresInside) ...[
          const SizedBox(height: AppSpacing.s),
          _scores(embedded: true),
        ],
      ],
      _stepFields(),
      _tagFields(),
    ];
    return AppListCard(children: [
      for (final section in sections)
        Padding(
          padding: const EdgeInsets.all(AppSpacing.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: section,
          ),
        ),
    ]);
  }

  List<Widget> _titleFields() => [
        const PublishFieldLabel('Titre'),
        Semantics(
          label: 'Titre',
          child: TextField(
            controller: _c.titleField,
            textAlignVertical: TextAlignVertical.center,
            maxLength: 120,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => _c.fieldChanged(),
            style: AppTextStyles.body,
            decoration: appFieldDecoration(
                hint: 'Ex. Curry de lentilles corail', counter: false),
          ),
        ),
        const SizedBox(height: AppSpacing.l),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const PublishFieldLabel('Durée totale'),
                  Semantics(
                    label: 'Durée totale',
                    child: TextField(
                      controller: _c.durationField,
                      textAlignVertical: TextAlignVertical.center,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => _c.fieldChanged(),
                      style: AppTextStyles.body,
                      decoration:
                          appFieldDecoration(hint: 'Ex. 30', suffix: 'min'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const PublishFieldLabel('Portions'),
                  PortionsStepper(
                    field: _c.portionsField,
                    fewer: _c.fewerPortions,
                    more: _c.morePortions,
                    onSet: _c.setPortions,
                    onTyped: _c.fieldChanged,
                  ),
                ],
              ),
            ),
          ],
        ),
      ];

  /// Type de plat et régime : un seul choix chacun.
  List<Widget> _typeFields() => [
        const PublishFieldLabel('Type de plat'),
        PublishChoices(
          choices: dishTypeChoices,
          selected: {if (_c.dishTypeId case final id?) id},
          onToggle: _c.toggleDishType,
        ),
        const SizedBox(height: AppSpacing.l),
        const PublishFieldLabel('Régime'),
        PublishChoices(
          choices: dietChoices,
          selected: {if (_c.dietId case final id?) id},
          onToggle: _c.toggleDiet,
        ),
      ];

  List<Widget> _ingredientFields() {
    final ingredients = _c.ingredients;
    return [
      const PublishFieldLabel('Ingrédients',
          hint: 'Choisis une suggestion pour que l\'ingrédient compte dans '
              'le score. Le sel et l\'eau peuvent rester sans quantité.'),
      for (final input in ingredients)
        IngredientRow(
          input: input,
          suggestions: _c.suggestions,
          onTyped: _c.fieldChanged,
          onUnitChanged: (unit) => _c.setUnit(input, unit),
          onRemove:
              ingredients.length == 1 ? null : () => _c.removeIngredient(input),
        ),
      AddRowButton(label: 'Ajouter un ingrédient', onPressed: _c.addIngredient),
    ];
  }

  List<Widget> _stepFields() {
    final fields = _c.stepFields;
    return [
      const PublishFieldLabel('Étapes'),
      for (final (i, field) in fields.indexed)
        StepRow(
          number: i + 1,
          field: field,
          onTyped: _c.fieldChanged,
          onRemove: fields.length == 1 ? null : () => _c.removeStep(field),
        ),
      AddRowButton(label: 'Ajouter une étape', onPressed: _c.addStep),
    ];
  }

  /// Allergènes et occasions : plusieurs choix possibles.
  List<Widget> _tagFields() => [
        const PublishFieldLabel('Contient (allergènes)',
            hint: 'Les personnes allergiques s\'en servent pour filtrer.'),
        PublishChoices(
          choices: allergenChoices,
          selected: _c.allergens,
          onToggle: _c.toggleAllergen,
        ),
        const SizedBox(height: AppSpacing.l),
        const PublishFieldLabel('Occasions (facultatif)'),
        PublishChoices(
          choices: occasionChoices,
          selected: _c.occasions,
          onToggle: _c.toggleOccasion,
        ),
      ];
}
