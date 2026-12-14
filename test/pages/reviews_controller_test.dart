import 'dart:async';

import 'package:eco_diet_v0/models/review.dart';
import 'package:eco_diet_v0/pages/recipe_infos/reviews_controller.dart';
import 'package:eco_diet_v0/services/ecodiet_api.dart';
import 'package:eco_diet_v0/services/review_service.dart';
import 'package:eco_diet_v0/utils/text_labels.dart' show notSavedMessage;
import 'package:flutter_test/flutter_test.dart';

RecipeComment _comment(int id, {String author = 'lea', bool hidden = false}) =>
    RecipeComment(
        id: id,
        recipeId: 'r1',
        authorId: author,
        authorPseudo: author,
        text: 'texte $id',
        createdAt: DateTime(2026, 11, 3),
        hidden: hidden);

/// Service d'avis et API, en mémoire.
class _FakeReviews implements ReviewService, EcoDietApi {
  _FakeReviews({this.userId = 'moi', this.connected = true});

  @override
  String? userId;
  final bool connected;

  List<RecipeComment> all = [_comment(1), _comment(2, author: 'moi')];
  int? rating;
  bool readable = true;
  bool accepts = true;
  Completer<void>? hold;

  /// Lecture des commentaires retenue tant qu'il n'est pas terminé.
  Completer<void>? holdReading;

  /// Vrai si l'envoi lance une erreur que le service n'a pas prévue.
  bool breaks = false;
  final List<String> calls = [];

  @override
  ReviewService? get reviews => connected ? this : null;

  @override
  void invalidateCatalogCache() => calls.add('cache vidé');

  @override
  Future<RatingSummary> summary(String recipeId) async {
    if (!readable) throw const ReviewException('illisible');
    return RatingSummary(
        ratingCount: rating == null ? 1 : 2, ratingSum: 5 + (rating ?? 0));
  }

  @override
  Future<int?> myRating(String recipeId) async => rating;

  @override
  Future<List<RecipeComment>> comments(String recipeId,
      {int limit = 100}) async {
    final read = List.of(all);
    await holdReading?.future;
    return read;
  }

  @override
  Future<Set<int>> myReports(Iterable<int> commentIds) async => const {};

  Future<void> _write(String call) async {
    calls.add(call);
    await hold?.future;
    if (breaks) throw StateError('réponse illisible');
    if (!accepts) throw const ReviewException('refusé');
  }

  @override
  Future<void> rate(String recipeId, int? rating) async {
    await _write('note $rating');
    this.rating = rating;
  }

  @override
  Future<int> addComment(String recipeId, String text) async {
    await _write('commente $text');
    all.insert(0, _comment(9, author: 'moi'));
    return 9;
  }

  @override
  Future<void> deleteComment(int commentId) async {
    await _write('supprime $commentId');
    all.removeWhere((c) => c.id == commentId);
  }

  @override
  Future<void> report(int commentId, ReportReason reason) =>
      _write('signale $commentId ${reason.code}');

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

Future<ReviewsController> _loaded(_FakeReviews api, {String? author}) async {
  final c = ReviewsController(recipeId: 'r1', authorId: author, api: api);
  addTearDown(c.dispose);
  await c.load();
  return c;
}

void main() {
  test('lecture : moyenne, commentaires, droits de chacun', () async {
    final c = await _loaded(_FakeReviews()
      ..all = [
        _comment(1),
        _comment(2, author: 'moi', hidden: true),
      ]);
    expect((c.isLoading, c.error, c.summary.average), (false, null, 5));
    expect(c.visibleCommentCount, 1);
    final [other, mine] = c.comments;
    expect((c.canDelete(other), c.canReport(other)), (false, true));
    expect((c.canDelete(mine), c.canReport(mine)), (true, false));
  });

  test('sa recette : peut supprimer les commentaires des autres', () async {
    final c = await _loaded(_FakeReviews(), author: 'moi');
    expect(c.isMyRecipe, isTrue);
    expect(c.comments.every(c.canDelete), isTrue);
  });

  test('sans compte : lire seulement', () async {
    final api = _FakeReviews(userId: null);
    final c = await _loaded(api);
    expect(c.isMyRecipe, isFalse);
    expect(c.comments.any((x) => c.canDelete(x) || c.canReport(x)), isFalse);
    expect(await c.rate(3), 'Connecte-toi pour noter cette recette.');
    expect(api.calls, isEmpty);
  });

  test('sans service d avis : partie absente', () async {
    final c = await _loaded(_FakeReviews(connected: false));
    expect(c.isAvailable, isFalse);
  });

  test('avis illisibles : le message du service', () async {
    final c = await _loaded(_FakeReviews()..readable = false);
    expect((c.isLoading, c.error), (false, 'illisible'));
  });

  test('noter, puis retirer sa note en la redonnant', () async {
    final api = _FakeReviews();
    final c = await _loaded(api);
    expect(await c.rate(3), isNull);
    expect((c.myRating, c.summary.average), (3, 4));
    expect(await c.rate(3), isNull);
    expect((c.myRating, c.summary.average), (null, 5));
    // Cache vidé avant l'envoi : les cartes relisent la bonne moyenne.
    expect(api.calls, ['cache vidé', 'note 3', 'cache vidé', 'note null']);
  });

  test('note refusée : le message, rien ne change', () async {
    final c = await _loaded(_FakeReviews()..accepts = false);
    expect(await c.rate(3), 'refusé');
    expect((c.myRating, c.isBusy), (null, false));
  });

  test('note enregistrée, moyenne illisible : pas d erreur, moyenne recalculée',
      () async {
    final api = _FakeReviews();
    final c = await _loaded(api);
    api.readable = false;
    expect(await c.rate(3), isNull);
    expect((c.myRating, c.summary.ratingCount, c.summary.average), (3, 2, 4));
    expect(await c.rate(1), isNull);
    expect((c.myRating, c.summary.ratingCount, c.summary.average), (1, 2, 3));
    expect(await c.rate(1), isNull);
    expect(
        (c.myRating, c.summary.ratingCount, c.summary.average), (null, 1, 5));
    expect(c.error, isNull);
  });

  test('avis illisibles, puis « Réessayer » : relus', () async {
    final api = _FakeReviews()..readable = false;
    final c = await _loaded(api);
    api.readable = true;
    final retrying = c.retry();
    expect(c.isLoading, isTrue, reason: 'l attente se voit');
    await retrying;
    expect((c.isLoading, c.error, c.comments.length), (false, null, 2));
  });

  test('connexion faite ailleurs : sa note est relue, une seule fois',
      () async {
    final api = _FakeReviews(userId: null);
    final c = await _loaded(api);
    api
      ..userId = 'moi'
      ..rating = 4;
    var changes = 0;
    c.addListener(() => changes++);
    await c.refreshAccount();
    expect((c.myRating, changes), (4, 1));
    await c.refreshAccount();
    expect(changes, 1, reason: 'même compte : rien à relire');
  });

  test('note donnée pendant une relecture : elle reste affichée', () async {
    final api = _FakeReviews(userId: null);
    final c = await _loaded(api);
    api
      ..userId = 'moi'
      ..holdReading = Completer();
    final refreshing = c.refreshAccount();
    expect(await c.rate(5), isNull);
    api.holdReading!.complete();
    await refreshing;
    expect((c.myRating, c.summary.ratingCount), (5, 2));
  });

  test('autre compte : sa note et ses signalements, jamais ceux d avant',
      () async {
    final api = _FakeReviews()..rating = 4;
    final c = await _loaded(api);
    await c.report(c.comments.first, ReportReason.spam);
    api
      ..userId = 'lea'
      ..holdReading = Completer();
    final refreshing = c.refreshAccount();
    expect((c.myRating, c.isReported(c.comments.first)), (null, false));
    api.holdReading!.complete();
    await refreshing;
    expect(c.myRating, 4);
  });

  test('envoi en cours : occupé jusqu à la réponse', () async {
    final api = _FakeReviews()..hold = Completer();
    final c = await _loaded(api);
    final sending = c.comment('Bon', onSent: () {});
    expect(c.isBusy, isTrue);
    // Supprimer ou signaler n'attend pas la fin d'un autre envoi.
    final deleting = c.delete(c.comments.last);
    expect(api.calls, contains('supprime 2'));
    api.hold!.complete();
    expect((await sending, await deleting), (null, null));
    expect(c.isBusy, isFalse);
  });

  test('deux notes d un coup : seule la première part', () async {
    final api = _FakeReviews()..hold = Completer();
    final c = await _loaded(api);
    final first = c.rate(3);
    expect(await c.rate(5), isNull);
    api.hold!.complete();
    expect(await first, isNull);
    expect(api.calls, ['cache vidé', 'note 3']);
    expect(c.myRating, 3);
  });

  test('erreur imprévue : un message, et on peut recommencer', () async {
    final api = _FakeReviews()..breaks = true;
    final c = await _loaded(api);
    expect(await c.comment('Bon', onSent: () => fail('pas envoyé')),
        notSavedMessage);
    expect(c.isBusy, isFalse);
  });

  test('commentaire : « envoyé » est dit avant la relecture', () async {
    final api = _FakeReviews();
    final c = await _loaded(api);
    final seen = <int>[];
    await c.comment('Bon', onSent: () => seen.add(c.comments.length));
    expect(seen, [2]);
    expect(c.comments, hasLength(3));
  });

  test('commenter, supprimer : la liste est relue', () async {
    final c = await _loaded(_FakeReviews());
    await c.comment('Bon', onSent: () {});
    expect(c.comments.map((x) => x.id), [9, 1, 2]);
    await c.delete(c.comments.last);
    expect(c.comments.map((x) => x.id), [9, 1]);
  });

  test('signaler : retenu ; refusé : non', () async {
    final api = _FakeReviews();
    final c = await _loaded(api);
    final comment = c.comments.first;
    expect(await c.report(comment, ReportReason.spam), isNull);
    expect(c.isReported(comment), isTrue);
    expect(api.calls, ['signale 1 spam'], reason: 'la moyenne ne change pas');

    api.accepts = false;
    expect(await c.report(c.comments.last, ReportReason.other), 'refusé');
    expect(c.isReported(c.comments.last), isFalse);
  });

  test('page fermée pendant un envoi : aucune erreur', () async {
    final api = _FakeReviews()..hold = Completer();
    final c = ReviewsController(recipeId: 'r1', api: api);
    await c.load();
    final sending = c.rate(4);
    c.dispose();
    api.hold!.complete();
    expect(await sending, isNull);
  });
}
