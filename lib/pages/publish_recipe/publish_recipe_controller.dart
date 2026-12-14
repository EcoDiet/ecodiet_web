import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show FocusNode, TextEditingController;

import '../../models/recipe_draft.dart';
import '../../rules/draft_ingredients.dart';
import '../../rules/season_calendar.dart';
import '../../services/ecodiet_api.dart';
import '../../services/recipe_publisher.dart';
import '../../services/social_service.dart' show SocialException;
import '../../utils/app_log.dart';
import '../../utils/text_labels.dart' show joinFrench;

/// Portions proposées par défaut, et au plus.
const _defaultPortions = 4;
const _maxPortions = 50;

/// Une ligne d'ingrédient en cours de saisie. Les champs appartiennent au
/// contrôleur : le texte et le curseur survivent à un changement de largeur.
class IngredientInput {
  final quantity = TextEditingController();
  final name = TextEditingController();
  final focus = FocusNode();
  IngredientUnit unit = IngredientUnit.gram;

  /// Ligne telle qu'elle sera publiée ; vide sans nom d'ingrédient.
  String get line =>
      composeIngredientLine(parseQuantity(quantity.text), unit, name.text);

  /// Comment les scores voient la ligne ; `null` si elle est vide.
  LineStatus? get status => line.isEmpty ? null : lineStatus(line);

  void _dispose() {
    quantity.dispose();
    name.dispose();
    focus.dispose();
  }
}

/// Saisie, contrôle et envoi d'une nouvelle recette. L'API est injectable
/// pour les tests.
class PublishRecipeController extends ChangeNotifier {
  PublishRecipeController({EcoDietApi? api}) : _api = api ?? EcoDietApi();

  final EcoDietApi _api;
  bool _disposed = false;

  // Champs de texte : la page les relie à l'écran et appelle [fieldChanged] à
  // chaque frappe.
  final titleField = TextEditingController();
  final durationField = TextEditingController();
  final portionsField = TextEditingController(text: '$_defaultPortions');
  final _ingredients = <IngredientInput>[IngredientInput()];
  final _stepFields = <TextEditingController>[TextEditingController()];

  Uint8List? _photo;
  int? _dishTypeId;
  int? _dietId;
  final _allergens = <int>{};
  final _occasions = <int>{};
  List<String> _suggestions = const [];
  String? _pseudo;
  bool _isSending = false;
  bool _tried = false;
  String? _error;

  /// Toujours une ligne au moins, même vide.
  List<IngredientInput> get ingredients => List.unmodifiable(_ingredients);
  List<TextEditingController> get stepFields => List.unmodifiable(_stepFields);

  Uint8List? get photo => _photo;
  int? get dishTypeId => _dishTypeId;
  int? get dietId => _dietId;
  Set<int> get allergens => Set.unmodifiable(_allergens);
  Set<int> get occasions => Set.unmodifiable(_occasions);

  /// Noms d'ingrédients proposés pendant la saisie ; vide tant qu'ils ne sont
  /// pas chargés.
  List<String> get suggestions => _suggestions;

  /// Signe l'aperçu ; `null` s'il n'est pas connu.
  String? get pseudo => _pseudo;
  bool get isSending => _isSending;

  /// Vrai après un essai de publication incomplet : ce qui manque passe en
  /// rouge, en entier.
  bool get tried => _tried;

  /// Erreur d'envoi ou de photo (pas les champs manquants).
  String? get error => _error;

  String get title => titleField.text.trim();

  /// `null` si la durée est vide ou hors limites (de 1 min à 24 h).
  int? get durationMinutes {
    final v = int.tryParse(durationField.text.trim());
    return v != null && v >= 1 && v <= 1440 ? v : null;
  }

  /// `null` si le nombre est vide ou hors limites.
  int? get portions {
    final v = _typedPortions;
    return v != null && v >= 1 && v <= _maxPortions ? v : null;
  }

  int? get _typedPortions => int.tryParse(portionsField.text.trim());

  /// Valeur du bouton « − » ; `null` s'il est inactif.
  int? get fewerPortions {
    final v = _typedPortions;
    return v != null && v > 1 ? v - 1 : null;
  }

  /// Valeur du bouton « + » ; `null` s'il est inactif. Un champ vidé reprend
  /// la valeur par défaut.
  int? get morePortions {
    final v = _typedPortions;
    if (v == null) return _defaultPortions;
    return v < _maxPortions ? v + 1 : null;
  }

  /// Lignes d'ingrédients telles qu'elles seront publiées.
  List<String> get lines =>
      _ingredients.map((i) => i.line).where((l) => l.isNotEmpty).toList();

  DraftScores scoresFor(int month) => scoreDraft(lines, month: month);

  /// Ce qui manque encore, en mots courts et dans l'ordre de la page (vide
  /// si la recette est prête à être publiée).
  List<String> get missing {
    final missing = <String>[];
    if (_photo == null) missing.add('la photo');
    if (title.length < 3) missing.add('le titre');
    if (durationMinutes == null) missing.add('la durée');
    if (portions == null) missing.add('les portions (de 1 à $_maxPortions)');
    if (_dishTypeId == null) missing.add('le type de plat');
    if (_dietId == null) missing.add('le régime');
    if (lines.isEmpty) missing.add('un ingrédient');
    // Sans quantité, le score se fonde sur un poids par défaut : on la demande,
    // sauf pour le sel, l'eau et les autres ingrédients sans effet sur le score.
    final withoutQuantity = [
      for (final input in _ingredients)
        if (input.name.text.trim().isNotEmpty &&
            parseQuantity(input.quantity.text) == null &&
            input.status != LineStatus.negligible)
          '« ${input.name.text.trim()} »',
    ];
    if (withoutQuantity.isNotEmpty) {
      missing.add('la quantité de ${joinFrench(withoutQuantity)}');
    }
    if (_stepFields.every((c) => c.text.trim().isEmpty)) {
      missing.add('une étape');
    }
    return missing;
  }

  /// Suggestions et pseudo : le formulaire s'utilise sans les attendre.
  Future<void> load() => Future.wait([_loadSuggestions(), _loadPseudo()]);

  Future<void> _loadSuggestions() async {
    try {
      final recipes = await _api.getAllRecipePreviews();
      _suggestions = ingredientSuggestions(
        recipes.expand((r) => r.ingredients),
        seasonNames: SeasonCalendar.instance.products.values.map((p) => p.name),
      );
      _notify();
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
      if (profile == null) return;
      _pseudo = profile.pseudo;
      _notify();
    } on SocialException {
      // Déjà tracée par le service ; l'aperçu se passe de signature.
    }
  }

  /// À appeler après chaque frappe : aperçu, scores et champs manquants
  /// suivent la saisie.
  void fieldChanged() => _notify();

  void setPortions(int value) {
    portionsField.text = '$value';
    _notify();
  }

  /// Choisir de nouveau le même type de plat (ou régime) le décoche.
  void toggleDishType(int id) {
    _dishTypeId = id == _dishTypeId ? null : id;
    _notify();
  }

  void toggleDiet(int id) {
    _dietId = id == _dietId ? null : id;
    _notify();
  }

  void toggleAllergen(int id) => _toggle(_allergens, id);

  void toggleOccasion(int id) => _toggle(_occasions, id);

  void _toggle(Set<int> selected, int id) {
    if (!selected.remove(id)) selected.add(id);
    _notify();
  }

  void addIngredient() {
    _ingredients.add(IngredientInput());
    _notify();
  }

  void setUnit(IngredientInput input, IngredientUnit unit) {
    input.unit = unit;
    _notify();
  }

  /// Sans effet sur la dernière ligne, ou sur une ligne déjà retirée : un
  /// second appui peut arriver avant que l'écran soit redessiné.
  void removeIngredient(IngredientInput input) {
    if (_ingredients.length == 1 || !_ingredients.remove(input)) return;
    input._dispose();
    _notify();
  }

  void addStep() {
    _stepFields.add(TextEditingController());
    _notify();
  }

  /// Mêmes règles que [removeIngredient].
  void removeStep(TextEditingController field) {
    if (_stepFields.length == 1 || !_stepFields.remove(field)) return;
    field.dispose();
    _notify();
  }

  void setPhoto(Uint8List bytes) {
    _photo = bytes;
    _error = null;
    _notify();
  }

  /// La photo choisie n'a pas pu être lue ; la précédente reste.
  void photoUnreadable() {
    _error = 'Impossible d\'ouvrir cette photo.';
    _notify();
  }

  /// Envoie la recette et renvoie de quoi ouvrir sa fiche ; `null` si elle
  /// n'est pas publiée ([tried] ou [error] disent pourquoi), ou si un envoi
  /// est déjà en cours.
  Future<({String id, String title})?> publish() async {
    if (_isSending) return null;
    if (missing.isNotEmpty) {
      _tried = true;
      _notify();
      return null;
    }
    final publisher = _api.recipePublisher;
    if (publisher == null) {
      _error = 'Connecte-toi pour publier une recette.';
      _notify();
      return null;
    }
    _isSending = true;
    _error = null;
    _notify();
    try {
      final title = this.title;
      final id = await publisher.publish(RecipeDraft(
        title: title,
        photo: _photo!,
        durationMinutes: durationMinutes!,
        portions: portions!,
        dishTypeId: _dishTypeId!,
        dietId: _dietId!,
        ingredients: lines,
        steps: _stepFields
            .map((c) => c.text.trim())
            .where((t) => t.isNotEmpty)
            .toList(),
        allergens: _allergens.toList(),
        occasions: _occasions.toList(),
      ));
      _api.invalidateCatalogCache();
      return (id: id, title: title);
    } on PublishException catch (e) {
      _error = e.message;
      return null;
    } finally {
      _isSending = false;
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    titleField.dispose();
    durationField.dispose();
    portionsField.dispose();
    for (final input in _ingredients) {
      input._dispose();
    }
    for (final field in _stepFields) {
      field.dispose();
    }
    super.dispose();
  }
}
