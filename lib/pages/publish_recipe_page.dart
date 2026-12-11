import 'dart:typed_data';
import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/ecodiet_api.dart';
import '../services/recipe_draft.dart';
import '../services/recipe_publisher.dart';
import '../services/nutrition_calculator.dart';
import '../services/season_calendar.dart';
import '../services/social_service.dart' show SocialException;
import '../widgets/carbon_badge.dart';
import '../widgets/choice_widgets.dart';
import '../widgets/health_badge.dart';
import '../utils/app_colors.dart';
import '../utils/app_log.dart';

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
  (3, 'Végan'),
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

const _green = AppColors.green;
const _orange = AppColors.orangeDark;
const _dark = AppColors.text;
const _muted = AppColors.mutedOlive;
const _line = Color(0xFFECE4D3);
const _border = AppColors.beigeBorder;
const _cream = AppColors.beige;
const _red = AppColors.error;

/// Largeur à partir de laquelle l'aperçu passe dans une colonne à gauche.
const _twoColumnsWidth = 900.0;

/// Portions proposées par défaut.
const _defaultPortions = 4;

class _IngredientRow {
  final quantity = TextEditingController();
  final name = TextEditingController();
  final focus = FocusNode();
  IngredientUnit unit = IngredientUnit.gram;

  String get line =>
      composeIngredientLine(parseQuantity(quantity.text), unit, name.text);

  void dispose() {
    quantity.dispose();
    name.dispose();
    focus.dispose();
  }
}

/// « la photo, le titre et la durée ».
String joinFrench(List<String> items) => items.length < 2
    ? items.join()
    : '${items.sublist(0, items.length - 1).join(', ')} et ${items.last}';

/// Formulaire « Nouvelle recette » : à gauche (en haut sur téléphone) un
/// aperçu de la carte telle qu'elle apparaîtra et les scores, recalculés à
/// chaque ingrédient avec le même calcul que le catalogue ; à droite le
/// formulaire ; en bas, ce qui manque encore et le bouton « Publier ».
class PublishRecipePage extends StatefulWidget {
  const PublishRecipePage({super.key, this.api});

  /// Pour les tests ; sinon l'API de l'application.
  final EcoDietApi? api;

  @override
  State<PublishRecipePage> createState() => _PublishRecipePageState();
}

class _PublishRecipePageState extends State<PublishRecipePage> {
  late final EcoDietApi _api = widget.api ?? EcoDietApi();
  final _titre = TextEditingController();
  final _duree = TextEditingController();
  final _portions = TextEditingController(text: '$_defaultPortions');
  final _ingredients = <_IngredientRow>[_IngredientRow()];
  final _etapes = <TextEditingController>[TextEditingController()];
  final _allergenesChoisis = <int>{};
  final _occasionsChoisies = <int>{};

  Uint8List? _photo;
  int? _typePlatId;
  int? _regimeId;
  List<String> _suggestions = const [];
  String? _pseudo;
  bool _sending = false;

  /// Vrai après un essai de publication incomplet : ce qui manque passe en
  /// rouge, en entier.
  bool _tried = false;

  /// Erreur d'envoi ou de photo (pas les champs manquants).
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadSuggestions();
    _loadPseudo();
  }

  Future<void> _loadSuggestions() async {
    try {
      final recipes = await _api.getAllRecettesPreview();
      final suggestions = ingredientSuggestions(
        recipes.expand((r) => r.ingredients),
        seasonNames: SeasonCalendar.instance.products.values.map((p) => p.name),
      );
      if (mounted) setState(() => _suggestions = suggestions);
    } catch (error, stack) {
      // Sans suggestions, le champ reste utilisable.
      appLog.w("Suggestions d'ingrédients non chargées",
          error: error, stackTrace: stack);
    }
  }

  /// Le pseudo signe l'aperçu ; sans lui, l'aperçu s'en passe.
  Future<void> _loadPseudo() async {
    try {
      final profile = await _api.social?.myProfile();
      if (mounted && profile != null) {
        setState(() => _pseudo = profile.pseudo);
      }
    } on SocialException {
      // Déjà tracée par le service ; l'aperçu se passe de signature.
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

  int? get _dureeValue {
    final v = int.tryParse(_duree.text.trim());
    return v != null && v >= 1 && v <= 1440 ? v : null;
  }

  int? get _portionsValue {
    final v = int.tryParse(_portions.text.trim());
    return v != null && v >= 1 && v <= 50 ? v : null;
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
      final bytes = await file.readAsBytes();
      setState(() {
        _photo = bytes;
        _error = null;
      });
    } catch (error, stack) {
      appLog.w('Photo de recette non lue', error: error, stackTrace: stack);
      setState(() => _error = 'Impossible d\'ouvrir cette photo.');
    }
  }

  /// Ce qui manque encore, en mots courts et dans l'ordre de la page (vide
  /// si la recette est prête à être publiée).
  List<String> _missing() {
    final missing = <String>[];
    if (_photo == null) missing.add('la photo');
    if (_titre.text.trim().length < 3) missing.add('le titre');
    if (_dureeValue == null) missing.add('la durée');
    if (_portionsValue == null) missing.add('les portions (de 1 à 50)');
    if (_typePlatId == null) missing.add('le type de plat');
    if (_regimeId == null) missing.add('le régime');
    if (_lines.isEmpty) missing.add('un ingrédient');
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
      missing.add('la quantité de ${joinFrench(sansQuantite)}');
    }
    if (_etapes.every((c) => c.text.trim().isEmpty)) {
      missing.add('une étape');
    }
    return missing;
  }

  Future<void> _publish() async {
    if (_missing().isNotEmpty) {
      setState(() => _tried = true);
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
        dureeMinute: _dureeValue!,
        portions: _portionsValue!,
        typePlatId: _typePlatId!,
        regimeId: _regimeId!,
        ingredients: _lines,
        etapes: _etapes
            .map((c) => c.text.trim())
            .where((t) => t.isNotEmpty)
            .toList(),
        allergenes: _allergenesChoisis.toList(),
        occasions: _occasionsChoisies.toList(),
      ));
      _api.invalidateCatalogCache();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Recette publiée !')),
      );
      Navigator.pushReplacementNamed(context, '/recipe',
          arguments: {'id': id, 'title': titre});
    } on PublishException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _changed() => setState(() {});

  // ── Mise en page ───────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _cream,
      body: SafeArea(
        child: LayoutBuilder(builder: (context, constraints) {
          final wide = constraints.maxWidth >= _twoColumnsWidth;
          final hPad = wide ? 24.0 : 16.0;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _centered(_header(), hPad),
              Expanded(
                child: wide
                    ? _centered(
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // L'aperçu reste en place pendant qu'on remplit
                            // le formulaire.
                            SizedBox(
                              width: 340,
                              child: SingleChildScrollView(
                                padding: const EdgeInsets.only(bottom: 24),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    _previewCard(),
                                    const SizedBox(height: 12),
                                    _scoreCard(),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 20),
                            Expanded(
                              child: SingleChildScrollView(
                                padding: const EdgeInsets.only(bottom: 24),
                                child: _formCard(scoresInside: false),
                              ),
                            ),
                          ],
                        ),
                        hPad,
                      )
                    : ListView(
                        padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 24),
                        children: [
                          _previewCard(),
                          const SizedBox(height: 12),
                          _formCard(scoresInside: true),
                        ],
                      ),
              ),
              _footer(hPad),
            ],
          );
        }),
      ),
    );
  }

  Widget _centered(Widget child, double hPad) => Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 1100 + 2 * hPad),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: hPad),
            child: child,
          ),
        ),
      );

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 12),
      child: Row(
        children: [
          if (Navigator.canPop(context))
            IconButton(
              tooltip: 'Retour',
              icon: const Icon(Icons.arrow_back_rounded, color: _muted),
              onPressed: () => Navigator.maybePop(context),
            ),
          const SizedBox(width: 4),
          const Flexible(
            child: Text(
              'Nouvelle recette',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: _dark,
                letterSpacing: -0.3,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// La carte telle qu'elle apparaîtra dans le catalogue ; la photo se
  /// choisit en touchant son emplacement.
  Widget _previewCard() {
    final title = _titre.text.trim();
    final meta = [
      if (_dureeValue != null) '$_dureeValue min',
      if (_portionsValue != null)
        '$_portionsValue portion${_portionsValue! > 1 ? 's' : ''}',
    ];
    return Container(
      decoration: _cardDecoration,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(aspectRatio: 16 / 10, child: _photoZone()),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title.isEmpty ? 'Titre de ta recette' : title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    height: 1.25,
                    color: title.isEmpty ? Colors.grey[400] : _dark,
                  ),
                ),
                const SizedBox(height: 4),
                Text.rich(
                  TextSpan(children: [
                    if (_pseudo != null)
                      TextSpan(
                        text: '@$_pseudo',
                        style: const TextStyle(
                            color: _green, fontWeight: FontWeight.w600),
                      ),
                    if (_pseudo != null && meta.isNotEmpty)
                      const TextSpan(text: '  ·  '),
                    TextSpan(text: meta.join('  ·  ')),
                  ]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: Colors.grey[700]),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _photoZone() {
    if (_photo != null) {
      return Material(
        color: Colors.white,
        child: InkWell(
          onTap: _sending ? null : _pickPhoto,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.memory(_photo!, fit: BoxFit.cover),
              Positioned(
                right: 10,
                bottom: 10,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.edit_rounded, size: 14, color: _dark),
                      SizedBox(width: 4),
                      Text('Changer',
                          style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: _dark)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    final missing = _tried;
    return Padding(
      padding: const EdgeInsets.all(8),
      child: CustomPaint(
        foregroundPainter:
            _DashedBorder(color: missing ? _red : const Color(0xFFB9AE98)),
        child: Material(
          color: const Color(0xFFFBF8F2),
          borderRadius: BorderRadius.circular(10),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: _sending ? null : _pickPhoto,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add_a_photo_outlined,
                    size: 30, color: missing ? _red : _green),
                const SizedBox(height: 6),
                Text(
                  'Ajouter une photo',
                  style: TextStyle(
                    color: missing ? _red : _green,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Format paysage, plat bien éclairé',
                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static final _cardDecoration = BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(14),
    border: Border.all(color: const Color(0xFFE2D8C4)),
  );

  /// Le formulaire, en sections séparées par un trait.
  Widget _formCard({required bool scoresInside}) {
    final sections = <Widget>[
      _section([
        _label('Titre'),
        TextField(
          controller: _titre,
          textAlignVertical: TextAlignVertical.center,
          maxLength: 120,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => _changed(),
          decoration: _input(hint: 'Ex. Curry de lentilles corail'),
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _label('Durée totale'),
                  TextField(
                    controller: _duree,
                    textAlignVertical: TextAlignVertical.center,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => _changed(),
                    decoration: _input(hint: '30', suffix: 'min'),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _label('Portions'),
                  _portionsStepper(),
                ],
              ),
            ),
          ],
        ),
      ]),
      _section([
        _label('Type de plat'),
        _singleChoice(
            _typesPlat, _typePlatId, (id) => setState(() => _typePlatId = id)),
        const SizedBox(height: 14),
        _label('Régime'),
        _singleChoice(
            _regimes, _regimeId, (id) => setState(() => _regimeId = id)),
      ]),
      _section([
        _label('Ingrédients',
            hint: 'Choisis une suggestion pour que l\'ingrédient compte dans '
                'le score. Le sel et l\'eau peuvent rester sans quantité.'),
        for (final row in _ingredients) _ingredientRow(row),
        _addButton('Ajouter un ingrédient',
            () => setState(() => _ingredients.add(_IngredientRow()))),
        if (scoresInside) ...[
          const SizedBox(height: 8),
          _scoreCard(embedded: true),
        ],
      ]),
      _section([
        _label('Étapes'),
        for (var i = 0; i < _etapes.length; i++) _stepRow(i),
        _addButton('Ajouter une étape',
            () => setState(() => _etapes.add(TextEditingController()))),
      ]),
      _section([
        _label('Contient (allergènes)',
            hint: 'Les personnes allergiques s\'en servent pour filtrer.'),
        _multiChoice(_allergenes, _allergenesChoisis),
        const SizedBox(height: 14),
        _label('Occasions (facultatif)'),
        _multiChoice(_occasions, _occasionsChoisies),
      ]),
    ];
    return Container(
      decoration: _cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < sections.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: _line),
            sections[i],
          ],
        ],
      ),
    );
  }

  Widget _section(List<Widget> children) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      );

  Widget _label(String text, {String? hint}) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              text,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: _muted,
              ),
            ),
            if (hint != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(hint,
                    style: TextStyle(fontSize: 12, color: Colors.grey[600])),
              ),
          ],
        ),
      );

  InputDecoration _input({String? hint, String? suffix}) => InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: Colors.grey[400], fontSize: 14),
        suffixText: suffix,
        isDense: true,
        filled: true,
        fillColor: Colors.white,
        hoverColor: const Color(0xFFFBF8F2),
        counterText: '',
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: _border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: _green, width: 1.5),
        ),
      );

  /// − 4 + : le nombre reste modifiable au clavier.
  Widget _portionsStepper() {
    final value = int.tryParse(_portions.text.trim());
    void set(int v) {
      _portions.text = '$v';
      _changed();
    }

    Widget button(IconData icon, String tooltip, VoidCallback? onPressed) =>
        IconButton(
          tooltip: tooltip,
          visualDensity: VisualDensity.compact,
          icon: Icon(icon, size: 18),
          color: _green,
          onPressed: onPressed,
        );

    // Pas de hauteur fixe : comme le champ « Durée », la hauteur vient du
    // texte, pour que les deux restent alignés quelle que soit la police.
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _border),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          button(Icons.remove_rounded, 'Une portion de moins',
              value != null && value > 1 ? () => set(value - 1) : null),
          Expanded(
            child: TextField(
              controller: _portions,
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              onChanged: (_) => _changed(),
              style: const TextStyle(fontWeight: FontWeight.w600),
              // 11 + 1 px de bordure = les 12 px du champ « Durée ».
              decoration: const InputDecoration(
                isDense: true,
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(vertical: 11),
              ),
            ),
          ),
          button(
              Icons.add_rounded,
              'Une portion de plus',
              value == null
                  ? () => set(_defaultPortions)
                  : value < 50
                      ? () => set(value + 1)
                      : null),
        ],
      ),
    );
  }

  Widget _singleChoice(List<(int, String)> options, int? selected,
      ValueChanged<int?> onChanged) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final (id, label) in options)
          ToggleChip(
            label: label,
            selected: id == selected,
            onTap: () => onChanged(id == selected ? null : id),
          ),
      ],
    );
  }

  Widget _multiChoice(List<(int, String)> options, Set<int> selected) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final (id, label) in options)
          ToggleChip(
            label: label,
            selected: selected.contains(id),
            onTap: () => setState(() =>
                selected.contains(id) ? selected.remove(id) : selected.add(id)),
          ),
      ],
    );
  }

  /// Une ligne sur ordinateur ; sur téléphone, le produit d'abord puis la
  /// quantité dessous, pour que le nom reste lisible.
  Widget _ingredientRow(_IngredientRow row) {
    final line = row.line;
    final status = line.isEmpty ? null : lineStatus(line);
    final quantity = SizedBox(
      width: 72,
      child: TextField(
        controller: row.quantity,
        textAlignVertical: TextAlignVertical.center,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: _input(hint: 'Qté'),
        onChanged: (_) => _changed(),
      ),
    );
    final unit = SizedBox(
      width: 118,
      child: DropdownButtonFormField<IngredientUnit>(
        initialValue: row.unit,
        isExpanded: true,
        isDense: true,
        borderRadius: BorderRadius.circular(10),
        dropdownColor: Colors.white,
        decoration: _input(),
        items: [
          for (final unit in IngredientUnit.values)
            DropdownMenuItem(
              value: unit,
              child: Text(unit.label,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14)),
            ),
        ],
        onChanged: (v) => setState(() => row.unit = v ?? row.unit),
      ),
    );
    final trailing = [
      SizedBox(width: 30, child: Center(child: _statusIcon(status))),
      IconButton(
        tooltip: 'Retirer cet ingrédient',
        visualDensity: VisualDensity.compact,
        icon: const Icon(Icons.close_rounded, size: 18),
        color: _muted,
        onPressed: _ingredients.length == 1
            ? null
            : () => setState(() {
                  _ingredients.remove(row);
                  row.dispose();
                }),
      ),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: LayoutBuilder(builder: (context, constraints) {
        if (constraints.maxWidth >= 480) {
          return Row(children: [
            quantity,
            const SizedBox(width: 6),
            unit,
            const SizedBox(width: 6),
            Expanded(child: _ingredientName(row)),
            ...trailing,
          ]);
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(child: _ingredientName(row)),
              ...trailing,
            ]),
            const SizedBox(height: 6),
            Row(children: [quantity, const SizedBox(width: 6), unit]),
          ],
        );
      }),
    );
  }

  Widget _ingredientName(_IngredientRow row) {
    return RawAutocomplete<String>(
      textEditingController: row.name,
      focusNode: row.focus,
      optionsBuilder: (value) => matchingSuggestions(_suggestions, value.text),
      onSelected: (_) => _changed(),
      fieldViewBuilder: (context, controller, focusNode, onSubmitted) =>
          TextField(
        controller: controller,
        focusNode: focusNode,
        textAlignVertical: TextAlignVertical.center,
        decoration: _input(hint: 'Ingrédient (ex. tomate)'),
        onChanged: (_) => _changed(),
        onSubmitted: (_) => onSubmitted(),
      ),
      optionsViewBuilder: (context, onSelected, options) =>
          SuggestionList(options: options.toList(), onSelected: onSelected),
    );
  }

  Widget _statusIcon(LineStatus? status) {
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

  /// Scores recalculés à chaque ingrédient. [embedded] : dans le formulaire
  /// (téléphone), sur fond sable plutôt qu'en carte.
  Widget _scoreCard({bool embedded = false}) {
    final lines = _lines;
    final month = DateTime.now().month;
    final scores = scoreDraft(lines, month: month);
    final carbon = scores.carbon;
    final season = scores.season;
    final health = scores.health;

    final Widget carbonText;
    if (lines.isEmpty) {
      carbonText = Text('Ajoute des ingrédients pour voir les scores.',
          style: TextStyle(fontSize: 13, color: Colors.grey[600]));
    } else if (carbon == null) {
      carbonText = Text(
        'Pas encore de score carbone : ${scores.recognized} ingrédient(s) '
        'reconnu(s) sur ${scores.counted}. Il en faut au moins les trois quarts.',
        style: const TextStyle(fontSize: 13),
      );
    } else {
      carbonText = Row(children: [
        CarbonBadge(carbon: carbon),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'Impact ${carbon.grade.label.toLowerCase()} : ${carbon.intensityLabel}',
            style: const TextStyle(fontSize: 13),
          ),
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

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: embedded
          ? BoxDecoration(
              color: const Color(0xFFF8F4EC),
              borderRadius: BorderRadius.circular(12),
            )
          : _cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Scores en direct',
            style: TextStyle(
                fontSize: 13, fontWeight: FontWeight.w600, color: _muted),
          ),
          const SizedBox(height: 10),
          carbonText,
          if (health != null) ...[
            const SizedBox(height: 8),
            _healthLine(health, _portionsValue),
          ],
          if (seasonText != null) ...[
            const SizedBox(height: 8),
            Row(children: [
              Icon(Icons.eco_outlined,
                  size: 18,
                  color: season!.inSeason ? _green : Colors.grey[500]),
              const SizedBox(width: 8),
              Expanded(
                  child:
                      Text(seasonText, style: const TextStyle(fontSize: 13))),
            ]),
          ],
        ],
      ),
    );
  }

  /// « Note santé bonne : 180 kcal pour 100 g, 450 kcal par portion. »
  Widget _healthLine(RecipeNutrition health, int? portions) {
    final per100g = health.per100g.kcal.round();
    final perPortion =
        portions != null ? health.perPortion(portions).kcal.round() : null;
    return Row(children: [
      HealthBadge(nutrition: health),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          'Note santé ${health.grade.label.toLowerCase()} : $per100g kcal pour 100 g'
          '${perPortion != null ? ', $perPortion kcal par portion' : ''}.',
          style: const TextStyle(fontSize: 13),
        ),
      ),
    ]);
  }

  Widget _stepRow(int i) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 10),
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration:
                const BoxDecoration(color: _green, shape: BoxShape.circle),
            child: Text(
              '${i + 1}',
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _etapes[i],
              minLines: 2,
              maxLines: 6,
              maxLength: 1000,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => _changed(),
              decoration: _input(
                  hint: i == 0
                      ? 'Ex. Rincer les lentilles, puis…'
                      : 'Étape ${i + 1}'),
            ),
          ),
          IconButton(
            tooltip: 'Retirer cette étape',
            icon: const Icon(Icons.close_rounded, size: 18),
            color: _muted,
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
        style: TextButton.styleFrom(foregroundColor: _green),
        icon: const Icon(Icons.add_rounded, size: 18),
        label: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
      ),
    );
  }

  /// Barre fixe du bas : ce qui manque encore, puis « Publier la recette ».
  Widget _footer(double hPad) {
    final missing = _missing();
    final ready = missing.isEmpty;
    final String status;
    if (ready) {
      status = 'Prête à être publiée';
    } else if (_tried || missing.length <= 3) {
      status = 'Il manque ${joinFrench(missing)}.';
    } else {
      status = 'Il manque ${missing.take(2).join(', ')} '
          'et ${missing.length - 2} autres éléments.';
    }
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: _line)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: _centered(
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_error != null) _errorBox(_error!),
            Row(
              children: [
                if (ready)
                  const Padding(
                    padding: EdgeInsets.only(right: 6),
                    child: Icon(Icons.check_circle_rounded,
                        color: _green, size: 18),
                  ),
                Expanded(
                  child: Text(
                    status,
                    maxLines: _tried ? 4 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight:
                          ready || _tried ? FontWeight.w600 : FontWeight.w400,
                      color: ready
                          ? _green
                          : _tried
                              ? _red
                              : Colors.grey[700],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: _green,
                    minimumSize: const Size(0, 46),
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    shape: const StadiumBorder(),
                    textStyle: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  onPressed: _sending ? null : _publish,
                  icon: _sending
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.publish_rounded, size: 18),
                  label: Text(_sending ? 'Publication…' : 'Publier'),
                ),
              ],
            ),
          ],
        ),
        hPad,
      ),
    );
  }

  Widget _errorBox(String message) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFFDECEA),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(children: [
        const Icon(Icons.error_outline, color: _red, size: 20),
        const SizedBox(width: 8),
        Expanded(child: Text(message, style: const TextStyle(fontSize: 13))),
      ]),
    );
  }
}

/// Bordure en pointillés de l'emplacement photo.
class _DashedBorder extends CustomPainter {
  const _DashedBorder({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(
          Offset.zero & size, const Radius.circular(10)));
    for (final PathMetric metric in path.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 10) {
        canvas.drawPath(metric.extractPath(d, d + 5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => old.color != color;
}
