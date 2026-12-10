import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/ecodiet_api.dart';
import '../services/recipe_draft.dart';
import '../services/recipe_publisher.dart';
import '../services/nutrition_calculator.dart';
import '../services/season_calendar.dart';
import '../widgets/carbon_badge.dart';
import '../widgets/health_badge.dart';
import 'home/home_controller.dart';

// Identifiants des tables dim_* (identiques dans tous les projets : le
// catalogue est importé avec ses identifiants). publier_recette les vérifie.
const _typesPlat = [
  (5, 'Plat principal'),
  (3, 'Entrée'),
  (2, 'Dessert'),
  (1, 'Apéritif'),
  (4, 'Petit-déjeuner'),
  (6, 'Snack'),
];
const _regimes = [
  (1, 'Avec viande'),
  (2, 'Avec poisson, sans viande'),
  (4, 'Végétarien'),
  (3, 'Vegan'),
];
const _allergenes = [
  (5, 'Gluten'),
  (6, 'Lactose'),
  (9, 'Œuf'),
  (1, 'Arachide'),
  (4, 'Fruits à coque'),
  (3, 'Crustacés'),
  (7, 'Mollusques'),
  (10, 'Poisson'),
  (12, 'Soja'),
  (11, 'Sésame'),
  (2, 'Céleri'),
  (8, 'Moutarde'),
  (13, 'Sulfites'),
];
const _occasions = [
  (8, 'Quotidien'),
  (9, 'Rapide'),
  (3, 'Familial'),
  (4, 'Festif'),
  (1, 'Barbecue'),
  (2, 'Été'),
  (5, 'Hiver'),
  (6, 'Noël'),
  (7, 'Pâques'),
];
const _months = [
  'janvier', 'février', 'mars', 'avril', 'mai', 'juin', //
  'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre',
];

const _green = Color(0xFF2F6B3F);
const _orange = Color(0xFFEA853D);

class _IngredientRow {
  final quantity = TextEditingController();
  final name = TextEditingController();
  final focus = FocusNode();
  IngredientUnit unit = IngredientUnit.gram;

  String get line => ingredientLine(parseQuantity(quantity.text), unit, name.text);

  void dispose() {
    quantity.dispose();
    name.dispose();
    focus.dispose();
  }
}

/// Formulaire « Publier une recette ». Les scores (carbone, saison) se
/// recalculent à chaque ingrédient tapé, avec le même calcul que le catalogue.
class PublishRecipePage extends StatefulWidget {
  const PublishRecipePage({super.key});

  @override
  State<PublishRecipePage> createState() => _PublishRecipePageState();
}

class _PublishRecipePageState extends State<PublishRecipePage> {
  final _api = EcoDietApi();
  final _titre = TextEditingController();
  final _duree = TextEditingController();
  final _portions = TextEditingController();
  final _ingredients = <_IngredientRow>[_IngredientRow()];
  final _etapes = <TextEditingController>[TextEditingController()];
  final _allergenesChoisis = <int>{};
  final _occasionsChoisies = <int>{};

  Uint8List? _photo;
  int? _typePlatId;
  int? _regimeId;
  List<String> _suggestions = const [];
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadSuggestions();
  }

  Future<void> _loadSuggestions() async {
    try {
      final recipes = await _api.getAllRecettesPreview();
      final suggestions = ingredientSuggestions(
        recipes.expand((r) => r.ingredients),
        seasonNames: SeasonCalendar.instance.products.values.map((p) => p.name),
      );
      if (mounted) setState(() => _suggestions = suggestions);
    } catch (_) {
      // Sans suggestions, le champ reste utilisable.
    }
  }

  @override
  void dispose() {
    _titre.dispose();
    _duree.dispose();
    _portions.dispose();
    for (final row in _ingredients) {
      row.dispose();
    }
    for (final c in _etapes) {
      c.dispose();
    }
    super.dispose();
  }

  List<String> get _lines =>
      _ingredients.map((r) => r.line).where((l) => l.isNotEmpty).toList();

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
      final bytes = await file.readAsBytes();
      setState(() {
        _photo = bytes;
        _error = null;
      });
    } catch (_) {
      setState(() => _error = 'Impossible d\'ouvrir cette photo.');
    }
  }

  /// Tout ce qui manque encore, dans l'ordre du formulaire (vide si la
  /// recette est prête à être publiée).
  List<String> _validate() {
    final problems = <String>[];
    if (_photo == null) problems.add('Ajoute une photo de ta recette.');
    if (_titre.text.trim().length < 3) {
      problems.add('Donne un titre à ta recette.');
    }
    final duree = int.tryParse(_duree.text.trim());
    if (duree == null || duree < 1 || duree > 1440) {
      problems.add('Indique la durée totale, en minutes.');
    }
    final portions = int.tryParse(_portions.text.trim());
    if (portions == null || portions < 1 || portions > 50) {
      problems.add('Indique le nombre de portions (de 1 à 50).');
    }
    if (_typePlatId == null) problems.add('Choisis le type de plat.');
    if (_regimeId == null) problems.add('Choisis le régime de la recette.');
    if (_lines.isEmpty) problems.add('Ajoute au moins un ingrédient.');
    // Sans quantité, le score se fonde sur un poids par défaut : on la demande,
    // sauf pour le sel, l'eau et les autres ingrédients sans effet sur le score.
    final sansQuantite = [
      for (final row in _ingredients)
        if (row.name.text.trim().isNotEmpty &&
            parseQuantity(row.quantity.text) == null &&
            lineStatus(row.line) != LineStatus.negligible)
          '« ${row.name.text.trim()} »',
    ];
    if (sansQuantite.isNotEmpty) {
      problems.add('Indique la quantité de ${sansQuantite.join(', ')}.');
    }
    if (_etapes.every((c) => c.text.trim().isEmpty)) {
      problems.add('Ajoute au moins une étape.');
    }
    return problems;
  }

  Future<void> _publish() async {
    final problems = _validate();
    if (problems.isNotEmpty) {
      setState(() => _error = problems.length == 1
          ? problems.single
          : 'Il manque encore :\n• ${problems.join('\n• ')}');
      return;
    }
    final publisher = _api.recipePublisher;
    if (publisher == null) {
      setState(() => _error = 'Connecte-toi pour publier une recette.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final titre = _titre.text.trim();
      final id = await publisher.publish(RecipeDraft(
        titre: titre,
        photo: _photo!,
        dureeMinute: int.parse(_duree.text.trim()),
        portions: int.parse(_portions.text.trim()),
        typePlatId: _typePlatId!,
        regimeId: _regimeId!,
        ingredients: _lines,
        etapes: _etapes.map((c) => c.text.trim()).where((t) => t.isNotEmpty).toList(),
        allergenes: _allergenesChoisis.toList(),
        occasions: _occasionsChoisies.toList(),
      ));
      _api.invalidateCatalogCache();
      HomeController.invalidateCache();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Recette publiée\u00a0!')),
      );
      Navigator.pushReplacementNamed(context, '/recipe',
          arguments: {'id': id, 'title': titre});
    } on PublishException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Publier une recette')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                _photoPicker(),
                const SizedBox(height: 16),
                TextField(
                  controller: _titre,
                  maxLength: 120,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Titre'),
                ),
                const SizedBox(height: 8),
                _durationTypeRegime(),
                _sectionTitle('Ingrédients',
                    'Quantité, unité, puis le produit : choisis une suggestion pour qu\'il compte dans le score. Le sel et l\'eau peuvent rester sans quantité.'),
                ..._ingredients.map(_ingredientRow),
                _addButton('Ajouter un ingrédient',
                    () => setState(() => _ingredients.add(_IngredientRow()))),
                const SizedBox(height: 12),
                _scoreCard(),
                _sectionTitle('Étapes', null),
                for (var i = 0; i < _etapes.length; i++) _stepRow(i),
                _addButton('Ajouter une étape',
                    () => setState(() => _etapes.add(TextEditingController()))),
                _sectionTitle('Allergènes',
                    'Coche ce que contient la recette : les personnes allergiques s\'en servent pour filtrer.'),
                _chips(_allergenes, _allergenesChoisis),
                _sectionTitle('Occasions (facultatif)', null),
                _chips(_occasions, _occasionsChoisies),
                const SizedBox(height: 24),
                if (_error != null) _errorBox(_error!),
                SizedBox(
                  height: 48,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: _green),
                    onPressed: _sending ? null : _publish,
                    icon: _sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.publish_rounded),
                    label: Text(_sending ? 'Publication…' : 'Publier'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _photoPicker() {
    return AspectRatio(
      aspectRatio: 16 / 10,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _sending ? null : _pickPhoto,
          child: _photo == null
              ? const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add_a_photo_outlined, size: 40, color: _green),
                    SizedBox(height: 8),
                    Text('Ajouter une photo',
                        style: TextStyle(
                            color: _green, fontWeight: FontWeight.w600)),
                  ],
                )
              : Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.memory(_photo!, fit: BoxFit.cover),
                    Positioned(
                      right: 8,
                      bottom: 8,
                      child: Chip(
                        avatar: const Icon(Icons.edit, size: 16),
                        label: const Text('Changer'),
                        backgroundColor: Colors.white.withValues(alpha: 0.9),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _durationTypeRegime() {
    final duration = TextField(
      controller: _duree,
      keyboardType: TextInputType.number,
      decoration: const InputDecoration(
          labelText: 'Durée totale', suffixText: 'min'),
    );
    // Redessine la carte des scores : les valeurs par portion en dépendent.
    final portions = TextField(
      controller: _portions,
      keyboardType: TextInputType.number,
      onChanged: (_) => setState(() {}),
      decoration: const InputDecoration(labelText: 'Portions'),
    );
    final type = DropdownButtonFormField<int>(
      initialValue: _typePlatId,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Type de plat'),
      items: [
        for (final (id, label) in _typesPlat)
          DropdownMenuItem(value: id, child: Text(label)),
      ],
      onChanged: (v) => setState(() => _typePlatId = v),
    );
    final regime = DropdownButtonFormField<int>(
      initialValue: _regimeId,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Régime'),
      items: [
        for (final (id, label) in _regimes)
          DropdownMenuItem(value: id, child: Text(label)),
      ],
      onChanged: (v) => setState(() => _regimeId = v),
    );
    return LayoutBuilder(builder: (context, constraints) {
      if (constraints.maxWidth >= 560) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 140, child: duration),
            const SizedBox(width: 12),
            SizedBox(width: 110, child: portions),
            const SizedBox(width: 12),
            Expanded(child: type),
            const SizedBox(width: 12),
            Expanded(child: regime),
          ],
        );
      }
      return Column(children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: duration),
          const SizedBox(width: 12),
          Expanded(child: portions),
        ]),
        const SizedBox(height: 12),
        type,
        const SizedBox(height: 12),
        regime,
      ]);
    });
  }

  Widget _sectionTitle(String title, String? hint) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(
                  fontSize: 18, fontWeight: FontWeight.bold, color: _green)),
          if (hint != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(hint,
                  style: TextStyle(fontSize: 13, color: Colors.grey[700])),
            ),
        ],
      ),
    );
  }

  Widget _ingredientRow(_IngredientRow row) {
    final line = row.line;
    final status = line.isEmpty ? null : lineStatus(line);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(
            width: 64,
            child: TextField(
              controller: row.quantity,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(hintText: 'Qté', isDense: true),
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 112,
            child: DropdownButtonFormField<IngredientUnit>(
              initialValue: row.unit,
              isExpanded: true,
              isDense: true,
              items: [
                for (final unit in IngredientUnit.values)
                  DropdownMenuItem(
                    value: unit,
                    child: Text(unit.label, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => setState(() => row.unit = v ?? row.unit),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(child: _ingredientName(row)),
          SizedBox(width: 32, child: _statusIcon(status, line)),
          IconButton(
            tooltip: 'Retirer',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.close, size: 18),
            onPressed: _ingredients.length == 1
                ? null
                : () => setState(() {
                      _ingredients.remove(row);
                      row.dispose();
                    }),
          ),
        ],
      ),
    );
  }

  Widget _ingredientName(_IngredientRow row) {
    return RawAutocomplete<String>(
      textEditingController: row.name,
      focusNode: row.focus,
      optionsBuilder: (value) => matchingSuggestions(_suggestions, value.text),
      onSelected: (_) => setState(() {}),
      fieldViewBuilder: (context, controller, focusNode, onSubmitted) =>
          TextField(
        controller: controller,
        focusNode: focusNode,
        decoration: const InputDecoration(
            hintText: 'Ingrédient (ex. tomate)', isDense: true),
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => onSubmitted(),
      ),
      optionsViewBuilder: (context, onSelected, options) => Align(
        alignment: Alignment.topLeft,
        child: Material(
          elevation: 4,
          borderRadius: BorderRadius.circular(8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 240, maxWidth: 320),
            child: ListView(
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              children: [
                for (final option in options)
                  ListTile(
                    dense: true,
                    title: Text(option),
                    onTap: () => onSelected(option),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _statusIcon(LineStatus? status, String line) {
    switch (status) {
      case null:
        return const SizedBox.shrink();
      case LineStatus.recognized:
        return const Tooltip(
          message: 'Reconnu : compte dans le score carbone',
          child: Icon(Icons.check_circle, color: _green, size: 20),
        );
      case LineStatus.negligible:
        return Tooltip(
          message: 'Négligeable (eau, sel…) : sans effet sur le score',
          child: Icon(Icons.remove_circle_outline,
              color: Colors.grey[500], size: 20),
        );
      case LineStatus.unknown:
        return const Tooltip(
          message:
              'Pas reconnu : ne compte pas dans le score. Essaie une suggestion.',
          child: Icon(Icons.help_outline, color: _orange, size: 20),
        );
    }
  }

  Widget _scoreCard() {
    final lines = _lines;
    final month = DateTime.now().month;
    final scores = scoreDraft(lines, month: month);
    final carbon = scores.carbon;
    final season = scores.season;
    final health = scores.health;
    final portions = int.tryParse(_portions.text.trim());

    final Widget carbonText;
    if (lines.isEmpty) {
      carbonText = const Text('Ajoute des ingrédients pour voir le score.');
    } else if (carbon == null) {
      carbonText = Text(
        'Pas encore de score : ${scores.recognized} ingrédient(s) reconnu(s) '
        'sur ${scores.counted}. Il en faut au moins les trois quarts.',
      );
    } else {
      carbonText = Row(children: [
        CarbonBadge(carbon: carbon),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
              'Impact ${carbon.grade.label.toLowerCase()} : ${carbon.intensityLabel}'),
        ),
      ]);
    }

    final String? seasonText = season == null
        ? null
        : season.inSeason
            ? 'De saison en ${_months[month - 1]}.'
            : season.score == 0
                ? 'Hors saison en ${_months[month - 1]}'
                    '${season.hasImported ? ', avec un produit importé' : ''}.'
                : '${(season.score * 100).round()} % des produits frais sont de saison '
                    'en ${_months[month - 1]}'
                    '${season.hasImported ? ', et la recette contient un produit importé' : ''}.';

    return Card(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Scores calculés automatiquement',
                style: TextStyle(fontWeight: FontWeight.bold, color: _green)),
            const SizedBox(height: 8),
            carbonText,
            if (health != null) ...[
              const SizedBox(height: 6),
              _healthLine(health, portions),
            ],
            if (seasonText != null) ...[
              const SizedBox(height: 6),
              Text(seasonText),
            ],
          ],
        ),
      ),
    );
  }

  /// « Note santé bonne : 180 kcal pour 100 g, 450 kcal par portion. »
  Widget _healthLine(RecipeNutrition health, int? portions) {
    final per100g = health.per100g.kcal.round();
    final perPortion = portions != null && portions >= 1 && portions <= 50
        ? health.perPortion(portions).kcal.round()
        : null;
    return Row(children: [
      HealthBadge(nutrition: health),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          'Note santé ${health.grade.label.toLowerCase()} : $per100g kcal pour 100 g'
          '${perPortion != null ? ', $perPortion kcal par portion' : ''}.',
        ),
      ),
    ]);
  }

  Widget _stepRow(int i) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: TextField(
              controller: _etapes[i],
              minLines: 2,
              maxLines: 6,
              maxLength: 1000,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: 'Étape ${i + 1}'),
            ),
          ),
          IconButton(
            tooltip: 'Retirer',
            icon: const Icon(Icons.close, size: 18),
            onPressed: _etapes.length == 1
                ? null
                : () => setState(() => _etapes.removeAt(i).dispose()),
          ),
        ],
      ),
    );
  }

  Widget _addButton(String label, VoidCallback onPressed) {
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        onPressed: onPressed,
        icon: const Icon(Icons.add, color: _green),
        label: Text(label, style: const TextStyle(color: _green)),
      ),
    );
  }

  Widget _chips(List<(int, String)> options, Set<int> selected) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (id, label) in options)
          FilterChip(
            label: Text(label),
            selected: selected.contains(id),
            selectedColor: const Color(0xFFD7EBD9),
            onSelected: (on) =>
                setState(() => on ? selected.add(id) : selected.remove(id)),
          ),
      ],
    );
  }

  Widget _errorBox(String message) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFDECEA),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(children: [
        const Icon(Icons.error_outline, color: Color(0xFFC0392B)),
        const SizedBox(width: 8),
        Expanded(child: Text(message)),
      ]),
    );
  }
}
