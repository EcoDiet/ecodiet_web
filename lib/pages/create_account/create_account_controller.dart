import 'dart:async';

import 'package:email_validator/email_validator.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show TextEditingController;

import '../../models/recipe_display.dart';
import '../../services/ecodiet_api.dart';
import '../../services/recipe_filtering.dart' show dietLevelFromLabel;
import '../../services/social_service.dart' show pseudoFormatError;
import '../../services/taste_logic.dart';
import '../../services/taste_session.dart'
    show loadSwipeSession, saveSwipeResult;
import '../../utils/app_log.dart';
import '../../utils/text_labels.dart' show uncapitalizeFirst;

/// Attente sans frappe avant de vérifier le pseudo.
const _pseudoCheckDelay = Duration(milliseconds: 450);

/// Saisie des six étapes de l'inscription, contrôle et envoi. L'API est
/// injectable pour les tests.
class CreateAccountController extends ChangeNotifier {
  CreateAccountController({EcoDietApi? api}) : _api = api ?? EcoDietApi() {
    pseudoField.addListener(_onPseudoChanged);
  }

  /// Numéro de l'étape du swipe, la dernière ; la première est 0.
  static const tasteStep = 5;

  final EcoDietApi _api;
  bool _disposed = false;

  // Champs de texte : ils appartiennent au contrôleur, la saisie survit donc
  // au passage d'une étape à l'autre.
  final firstNameField = TextEditingController();
  final lastNameField = TextEditingController();
  final emailField = TextEditingController();
  final pseudoField = TextEditingController();
  final passwordField = TextEditingController();
  final confirmField = TextEditingController();
  final heightField = TextEditingController();
  final weightField = TextEditingController();
  final targetWeightField = TextEditingController();

  int _step = 0;
  bool _isSending = false;

  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  Timer? _pseudoTimer;

  /// Pseudo saisi, sans les espaces autour.
  String _pseudo = '';
  bool _isCheckingPseudo = false;
  bool? _isPseudoAvailable;

  /// Vérification lancée par « Continuer » ; un second appui attend la même.
  Future<void>? _requestedCheck;

  String? _gender;
  DateTime? _birthDate;
  String? _goal;
  String? _diet;
  final _allergies = <String>{};

  List<RecipeDisplayModel>? _swipeDeck;
  List<RecipeDisplayModel> _swipeCatalog = const [];
  List<SwipeVote>? _swipeVotes;
  String? _swipeDeckKey;
  String? _swipeError;
  int _swipeGeneration = 0;

  int get step => _step;
  bool get isSending => _isSending;

  bool get obscurePassword => _obscurePassword;
  bool get obscureConfirm => _obscureConfirm;
  bool get isCheckingPseudo => _isCheckingPseudo;

  /// Réponse du serveur pour le pseudo saisi ; `null` s'il n'est pas encore
  /// vérifié.
  bool? get isPseudoAvailable => _isPseudoAvailable;

  /// Mauvais format du pseudo, prêt à afficher ; `null` s'il est bon ou vide.
  String? get pseudoError =>
      _pseudo.isEmpty ? null : pseudoFormatError(_pseudo);

  String? get gender => _gender;
  DateTime? get birthDate => _birthDate;
  String? get goal => _goal;
  String? get diet => _diet;
  Set<String> get allergies => Set.unmodifiable(_allergies);

  /// Cartes à swiper ; `null` tant qu'elles ne sont pas chargées.
  List<RecipeDisplayModel>? get swipeDeck => _swipeDeck;

  /// Votes de la pile terminée ; `null` avant la dernière carte.
  List<SwipeVote>? get swipeVotes => _swipeVotes;
  String? get swipeError => _swipeError;

  /// Change à chaque nouvelle pile, pour repartir de la première carte.
  int get swipeGeneration => _swipeGeneration;

  void goToStep(int step) {
    _step = step;
    _notify();
    if (step == tasteStep) _prepareSwipeDeck();
  }

  // ── Étape 1 : compte ──────────────────────────────────────────────────────

  void togglePassword() {
    _obscurePassword = !_obscurePassword;
    _notify();
  }

  void toggleConfirm() {
    _obscureConfirm = !_obscureConfirm;
    _notify();
  }

  void _onPseudoChanged() {
    final pseudo = pseudoField.text.trim();
    // Le champ prévient aussi quand seul le curseur bouge.
    if (pseudo == _pseudo) return;
    _pseudo = pseudo;
    _pseudoTimer?.cancel();
    _isCheckingPseudo = false;
    _isPseudoAvailable = null;
    _requestedCheck = null;
    _notify();
    if (pseudo.isEmpty || pseudoError != null) return;
    _pseudoTimer = Timer(_pseudoCheckDelay, _checkPseudo);
  }

  /// Demande au serveur si le pseudo saisi est libre. La réponse est ignorée
  /// s'il a changé entre-temps.
  Future<void> _checkPseudo() async {
    _pseudoTimer?.cancel();
    final pseudo = _pseudo;
    _isCheckingPseudo = true;
    _notify();
    final available = await _api.isPseudoAvailable(pseudo);
    if (pseudo != _pseudo) return;
    _isCheckingPseudo = false;
    _isPseudoAvailable = available;
    _notify();
  }

  /// Contrôle l'étape 1. Renvoie ce qui empêche de continuer, ou `null` si
  /// tout est bon.
  Future<String?> checkAccount() async {
    // Tous les champs mal remplis d'un coup, plutôt qu'un seul à la fois.
    final problems = [
      if (firstNameField.text.trim().isEmpty) 'Le prénom est requis.',
      if (lastNameField.text.trim().isEmpty) 'Le nom est requis.',
      if (!EmailValidator.validate(emailField.text.trim()))
        'Adresse e-mail invalide.',
      if (_pseudo.isEmpty) 'Le pseudo est requis.',
      if (pseudoError case final error?) 'Pseudo : ${uncapitalizeFirst(error)}',
      if (passwordField.text.length < 8)
        'Le mot de passe doit contenir au moins 8 caractères.',
      if (passwordField.text != confirmField.text)
        'Les mots de passe ne correspondent pas.',
    ];
    if (problems.isNotEmpty) return problems.join('\n');
    if (!_isCheckingPseudo && _isPseudoAvailable == null) {
      _requestedCheck = _checkPseudo();
    }
    await _requestedCheck;
    // Vérification pas finie, ou pseudo changé pendant l'attente.
    if (_isPseudoAvailable == null) {
      return 'Vérification en cours, réessaie dans un instant.';
    }
    // L'e-mail ne peut pas être vérifié à l'avance (Supabase ne dit pas qui
    // a un compte) : un e-mail déjà inscrit est signalé à l'inscription.
    return _isPseudoAvailable == false ? 'Ce pseudo est déjà pris.' : null;
  }

  // ── Étapes 2 à 5 : profil, objectif, régime, allergies ────────────────────

  void setGender(String value) {
    _gender = value;
    _notify();
  }

  void setBirthDate(DateTime value) {
    _birthDate = value;
    _notify();
  }

  void setGoal(String value) {
    _goal = value;
    _notify();
  }

  void setDiet(String value) {
    _diet = value;
    _notify();
  }

  void toggleAllergy(String value) {
    if (!_allergies.remove(value)) _allergies.add(value);
    _notify();
  }

  // ── Étape 6 : goûts (swipe) ───────────────────────────────────────────────

  /// Charge les cartes du swipe selon le régime et les allergies choisis.
  /// Si ces choix n'ont pas changé, le swipe déjà fait est conservé.
  Future<void> _prepareSwipeDeck({bool force = false}) async {
    final diet = _diet;
    final key = '$diet|${(_allergies.toList()..sort()).join(',')}';
    if (!force && key == _swipeDeckKey && _swipeError == null) return;
    _swipeDeckKey = key;
    _swipeDeck = null;
    _swipeVotes = null;
    _swipeError = null;
    _notify();
    try {
      final session = await loadSwipeSession(
        _api,
        SwipeConstraints(
          blockedKeywords: allergyKeywords(_allergies),
          minDiet: diet == null ? null : dietLevelFromLabel(diet),
        ),
      );
      if (key != _swipeDeckKey) return;
      _swipeCatalog = session.catalog;
      _swipeDeck = session.deck;
      _swipeGeneration++;
      if (session.deck.isEmpty) {
        _swipeError = 'Aucune recette à proposer pour le moment.';
      }
      _notify();
    } catch (error, stack) {
      appLog.w('Erreur chargement des cartes du swipe',
          error: error, stackTrace: stack);
      if (key != _swipeDeckKey) return;
      _swipeError = 'Impossible de charger les recettes.';
      _notify();
    }
  }

  Future<void> retrySwipeDeck() => _prepareSwipeDeck(force: true);

  void finishSwipe(List<SwipeVote> votes) {
    _swipeVotes = votes;
    _notify();
  }

  /// Repropose les mêmes cartes, depuis la première.
  void restartSwipe() {
    _swipeVotes = null;
    _swipeGeneration++;
    _notify();
  }

  // ── Envoi ─────────────────────────────────────────────────────────────────

  /// Crée le compte, puis enregistre les goûts. `error` est `null` si le
  /// compte est créé. Renvoie `null` si un envoi est déjà en cours : un second
  /// appui peut arriver avant que l'écran soit redessiné.
  Future<({String? error, bool needsEmailConfirmation})?> register() async {
    if (_isSending) return null;
    _isSending = true;
    _notify();
    final result = await _api.register(
      email: emailField.text.trim(),
      password: passwordField.text,
      lastName: _textOrNull(lastNameField),
      firstName: _textOrNull(firstNameField),
      pseudo: _textOrNull(pseudoField),
      profile: _profile,
    );
    final votes = _swipeVotes;
    if (result.isSuccess && _swipeDeck != null && votes != null) {
      // Pas encore connecté : goûts gardés sur l'appareil, rangés sous
      // l'e-mail. À la première connexion, les swipes partent au serveur et
      // les coups de cœur rejoignent les favoris.
      await saveSwipeResult(
        _api,
        _swipeCatalog,
        votes,
        email: emailField.text.trim(),
        userId: result.data?.userId,
        source: 'onboarding',
      );
    }
    _isSending = false;
    // Le pseudo a pu être pris entre-temps : à vérifier de nouveau.
    if (!result.isSuccess) _isPseudoAvailable = null;
    _notify();
    return (
      error: result.isSuccess
          ? null
          : result.error ?? 'Erreur lors de la création du compte',
      needsEmailConfirmation:
          result.isSuccess && _api.lastSignupNeedsEmailConfirmation,
    );
  }

  /// Réponses des étapes 2 à 5, sans celles qui manquent. Les clés sont celles
  /// de la table `utilisateurs`.
  Map<String, dynamic> get _profile {
    final height = _numberOrNull(heightField);
    final weight = _numberOrNull(weightField);
    final targetWeight = _numberOrNull(targetWeightField);
    return {
      if (_diet != null) 'regime': _diet,
      if (_goal != null) 'objectif': _goal,
      if (_gender != null) 'genre': _gender,
      if (_birthDate case final date?) 'date_naissance': _isoDate(date),
      if (height != null) 'taille_cm': height,
      if (weight != null) 'poids_kg': weight,
      if (targetWeight != null) 'poids_cible_kg': targetWeight,
      if (_allergies.isNotEmpty) 'allergies': _allergies.join(','),
    };
  }

  static String? _textOrNull(TextEditingController field) {
    final text = field.text.trim();
    return text.isEmpty ? null : text;
  }

  /// « 60,5 » comme « 60.5 ».
  static double? _numberOrNull(TextEditingController field) =>
      double.tryParse(field.text.trim().replaceAll(',', '.'));

  /// « 2000-01-05 ».
  static String _isoDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _pseudoTimer?.cancel();
    for (final field in [
      firstNameField,
      lastNameField,
      emailField,
      pseudoField,
      passwordField,
      confirmField,
      heightField,
      weightField,
      targetWeightField,
    ]) {
      field.dispose();
    }
    super.dispose();
  }
}
