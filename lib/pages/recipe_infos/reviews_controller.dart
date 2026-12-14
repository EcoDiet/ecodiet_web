import 'package:flutter/foundation.dart';

import '../../models/review.dart';
import '../../services/ecodiet_api.dart';
import '../../services/review_service.dart';
import '../../utils/app_log.dart';
import '../../utils/text_labels.dart' show notSavedMessage;

/// Avis d'une recette : moyenne, sa propre note et commentaires. L'API est
/// injectable pour les tests.
///
/// Chaque action renvoie `null` si elle est enregistrée, sinon le message à
/// afficher.
class ReviewsController extends ChangeNotifier {
  ReviewsController({required this.recipeId, this.authorId, EcoDietApi? api})
      : _api = api ?? EcoDietApi();

  final String recipeId;

  /// Auteur de la recette : il ne la note pas, et peut supprimer les
  /// commentaires de sa page.
  final String? authorId;
  final EcoDietApi _api;
  bool _disposed = false;

  bool _isLoading = true;
  bool _isBusy = false;
  String? _error;
  RatingSummary _summary = const RatingSummary();
  int? _myRating;
  List<RecipeComment> _comments = const [];
  Set<int> _reported = const {};

  /// Compte pour lequel les avis ont été lus.
  String? _accountId;

  /// Change à chaque lecture : une réponse dépassée ne compte plus.
  int _loadVersion = 0;

  /// Change à chaque note enregistrée : une lecture partie avant ne la
  /// recouvre pas.
  int _ratingVersion = 0;

  ReviewService? get _service => _api.reviews;
  String? get _userId => _service?.userId;

  /// Faux sans service d'avis : la partie n'est pas affichée.
  bool get isAvailable => _service != null;
  bool get isLoading => _isLoading;

  /// Envoi d'une note ou d'un commentaire en cours.
  bool get isBusy => _isBusy;

  /// Message si les avis n'ont pas pu être lus.
  String? get error => _error;
  RatingSummary get summary => _summary;
  int? get myRating => _myRating;
  List<RecipeComment> get comments => List.unmodifiable(_comments);

  /// Sans ceux masqués après signalement, que seul leur auteur voit encore.
  int get visibleCommentCount => _comments.where((c) => !c.hidden).length;

  bool get isLoggedIn => _userId != null;
  bool get isMyRecipe => authorId != null && authorId == _userId;
  bool isMine(RecipeComment comment) => comment.authorId == _userId;
  bool canDelete(RecipeComment comment) => isMine(comment) || isMyRecipe;
  bool canReport(RecipeComment comment) => isLoggedIn && !isMine(comment);
  bool isReported(RecipeComment comment) => _reported.contains(comment.id);

  Future<void> load() async {
    final service = _service;
    if (service == null) return;
    _accountId = _userId;
    final version = ++_loadVersion;
    final ratingVersion = _ratingVersion;
    String? failure;
    try {
      late final RatingSummary summary;
      late final int? myRating;
      late final List<RecipeComment> comments;
      await Future.wait([
        service.summary(recipeId).then((v) => summary = v),
        service.myRating(recipeId).then((v) => myRating = v),
        service.comments(recipeId).then((v) => comments = v),
      ]);
      final reported = await service.myReports(comments.map((c) => c.id));
      if (version != _loadVersion) return;
      if (ratingVersion == _ratingVersion) {
        _summary = summary;
        _myRating = myRating;
      }
      _comments = comments;
      _reported = reported;
    } on ReviewException catch (error) {
      // Déjà dans le journal du service.
      failure = error.message;
    } catch (error, stack) {
      appLog.w('Avis illisibles', error: error, stackTrace: stack);
      failure = 'Avis indisponibles pour le moment.';
    }
    if (version != _loadVersion) return;
    _error = failure;
    _isLoading = false;
    _notify();
  }

  /// Relit les avis après un échec, en montrant l'attente.
  Future<void> retry() {
    _isLoading = true;
    _notify();
    return load();
  }

  /// Relit les avis si le compte a changé depuis la dernière lecture : sa
  /// note et ses signalements sont ceux de la personne connectée.
  Future<void> refreshAccount() async {
    if (_accountId == _userId) return;
    _myRating = null;
    _reported = const {};
    await load();
  }

  /// Donne une note de 1 à 5 ; redonner sa note actuelle la retire.
  Future<String?> rate(int value) async {
    // Second appui avant que les étoiles ne se grisent.
    if (_isBusy) return null;
    if (!isLoggedIn) return 'Connecte-toi pour noter cette recette.';
    final rating = value == _myRating ? null : value;
    return _busyWhile((service) async {
      _api.invalidateCatalogCache();
      await service.rate(recipeId, rating);
      _ratingVersion++;
      final before = _myRating;
      _myRating = rating;
      try {
        _summary = await service.summary(recipeId);
      } on ReviewException {
        // La note est enregistrée : ne pas annoncer un échec parce que la
        // moyenne est illisible (erreur déjà dans le journal du service).
        _summary = _summary.withRating(before: before, after: rating);
      }
    });
  }

  /// [onSent] : le commentaire est enregistré, la liste pas encore relue.
  Future<String?> comment(String text, {required VoidCallback onSent}) =>
      _busyWhile((service) async {
        _api.invalidateCatalogCache();
        await service.addComment(recipeId, text);
        onSent();
        await load();
      });

  Future<String?> delete(RecipeComment comment) => _send((service) async {
        _api.invalidateCatalogCache();
        await service.deleteComment(comment.id);
        await load();
      });

  Future<String?> report(RecipeComment comment, ReportReason reason) =>
      _send((service) async {
        await service.report(comment.id, reason);
        _reported = {..._reported, comment.id};
        _notify();
      });

  /// Note ou commentaire : un envoi à la fois, les boutons attendent.
  Future<String?> _busyWhile(
      Future<void> Function(ReviewService) action) async {
    _isBusy = true;
    _notify();
    final error = await _send(action);
    _isBusy = false;
    _notify();
    return error;
  }

  /// Les cartes affichent la moyenne : chaque action qui la change vide
  /// d'abord le catalogue en cache. Avant l'envoi, pour qu'un rechargement
  /// déclenché par [ReviewService.changes] ne relise pas l'ancien.
  Future<String?> _send(Future<void> Function(ReviewService) action) async {
    final service = _service;
    if (service == null) return null;
    try {
      await action(service);
      return null;
    } on ReviewException catch (error) {
      return error.message;
    } catch (error, stack) {
      appLog.w('Avis non enregistré', error: error, stackTrace: stack);
      return notSavedMessage;
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
