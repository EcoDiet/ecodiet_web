import 'dart:async';

import 'package:eco_diet_v0/models/quiz.dart';
import 'package:eco_diet_v0/pages/quiz/quiz_controller.dart';
import 'package:eco_diet_v0/pages/quiz/quiz_page.dart';
import 'package:eco_diet_v0/services/ecodiet_api.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_account.dart';

// État et actions du quiz. `quiz_page_test.dart` couvre la page entière.

/// Question dont les réponses sont [answers], la bonne à la place [correct],
/// ou aucune bonne si [correct] est `null`.
QuizQuestion _q(String text, List<String> answers,
        {required int? correct, String? explanation}) =>
    QuizQuestion(
      quizId: 7,
      questionText: text,
      explanation: explanation,
      options: [
        for (final (i, answer) in answers.indexed)
          QuizOption(
              questionId: 1, optionText: answer, isCorrect: i == correct),
      ],
    );

/// Fausse API : seules les méthodes utilisées par le quiz sont simulées.
class _FakeApi implements EcoDietApi {
  final List<String> calls = [];

  /// `null` si les informations du quiz sont illisibles.
  Quiz? quiz = Quiz(quizId: 7, title: 'Les saisons');

  /// Trois questions ; les bonnes réponses sont aux places 1, 0 et 2.
  List<QuizQuestion> questions = [
    _q('Légume d\'été ?', ['Poireau', 'Tomate'],
        correct: 1, explanation: 'La tomate aime la chaleur.'),
    _q('Fruit d\'automne ?', ['Pomme', 'Fraise'], correct: 0),
    _q('Résiste au gel ?', ['Courgette', 'Melon', 'Chou'], correct: 2),
  ];

  /// Lancées à la lecture du quiz ou de ses questions, si elles sont données.
  Object? quizFailure;
  Object? questionsFailure;

  /// Retiennent la lecture du quiz, celle des questions ou l'envoi du score.
  Completer<void>? quizHold;
  Completer<void>? questionsHold;
  Completer<void>? scoreHold;

  /// Faux si le serveur refuse le score.
  bool saves = true;

  List<String> get scores => [
        for (final call in calls)
          if (call.startsWith('score ')) call,
      ];

  @override
  Future<Quiz?> getQuizById(int quizId) async {
    calls.add('quiz $quizId');
    await quizHold?.future;
    if (quizFailure case final failure?) throw failure;
    return quiz;
  }

  @override
  Future<List<QuizQuestion>> getQuizQuestions(int quizId) async {
    calls.add('questions $quizId');
    await questionsHold?.future;
    if (questionsFailure case final failure?) throw failure;
    return questions;
  }

  @override
  Future<bool> saveQuizScore(int quizId, int score, int totalQuestions) async {
    calls.add('score $quizId : $score/$totalQuestions');
    await scoreHold?.future;
    return saves;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

/// Dit si une page écoute encore le contrôleur.
class _ListenedController extends QuizController {
  _ListenedController({required super.id, super.api});

  bool get isListened => hasListeners;
}

/// Répond à chaque question, puis passe à la suite.
void _play(QuizController c, List<int> answers) {
  for (final answer in answers) {
    c.selectAnswer(answer);
    c.nextQuestion();
  }
}

void main() {
  late _FakeApi api;

  setUp(() => api = _FakeApi());

  QuizController controller({String? id = '7'}) {
    final c = QuizController(id: id, api: api);
    addTearDown(c.dispose);
    return c;
  }

  /// Quiz chargé, à la première question ; les lectures sont oubliées.
  Future<QuizController> loaded() async {
    final c = controller();
    await c.load();
    api.calls.clear();
    return c;
  }

  /// Compte les avertissements envoyés à la page à partir de maintenant.
  List<void> notifications(QuizController c) {
    final received = <void>[];
    c.addListener(() => received.add(null));
    return received;
  }

  group('chargement', () {
    test('attente, puis la première question', () async {
      final c = controller();
      final received = notifications(c);
      expect(c.isLoading, isTrue);
      expect(c.questions, isEmpty);
      expect(api.calls, isEmpty);

      await c.load();
      expect(c.isLoading, isFalse);
      expect(c.loadFailed, isFalse);
      expect(c.isCompleted, isFalse);
      expect(c.questions, hasLength(3));
      expect(c.currentQuestionIndex, 0);
      expect(c.hasAnswered, isFalse);
      expect(c.selectedAnswerIndex, isNull);
      expect(c.score, 0);
      expect(received, hasLength(1));
    });

    test('la question garde texte, réponses, bonne réponse et explication',
        () async {
      final c = await loaded();
      final first = c.questions.first;
      expect(first.question, 'Légume d\'été ?');
      expect(first.options, ['Poireau', 'Tomate']);
      expect(first.correctAnswerIndex, 1);
      expect(first.explanation, 'La tomate aime la chaleur.');
      expect(c.questions[1].explanation, isNull);
      expect(c.currentQuestion, same(first));
    });

    test('le quiz d abord, ses questions ensuite', () async {
      final hold = api.quizHold = Completer<void>();
      final c = controller();
      final loading = c.load();
      await pumpEventQueue();
      expect(api.calls, ['quiz 7']);

      hold.complete();
      await loading;
      expect(api.calls, ['quiz 7', 'questions 7']);
    });

    test('question sans bonne réponse : écartée', () async {
      api.questions[1] = _q('Mal remplie', ['Pomme', 'Fraise'], correct: null);
      api.questions.add(_q('Sans réponse', [], correct: null));
      final c = await loaded();
      expect([for (final q in c.questions) q.question],
          ['Légume d\'été ?', 'Résiste au gel ?']);
    });

    test('aucune question : ni attente ni échec', () async {
      api.questions = [];
      final c = await loaded();
      expect(c.questions, isEmpty);
      expect(c.isLoading, isFalse);
      expect(c.loadFailed, isFalse);

      // Rien à jouer : une réponse ne compte pas.
      c.selectAnswer(0);
      expect(c.hasAnswered, isFalse);
    });
  });

  group('identifiant absent ou invalide', () {
    for (final id in [null, '', 'abc', '7.5']) {
      test('${id == null ? 'absent' : '« $id »'} : rien à attendre ni à lire',
          () async {
        final c = controller(id: id);
        final received = notifications(c);
        // Dès la première image, sans passer par l'attente.
        expect(c.isLoading, isFalse);

        await c.load();
        expect(c.isLoading, isFalse);
        expect(c.loadFailed, isFalse);
        expect(c.questions, isEmpty);
        expect(api.calls, isEmpty);
        expect(received, isEmpty);
      });
    }
  });

  group('données illisibles', () {
    test('questions : échec', () async {
      api.questionsFailure = Exception('panne');
      final c = controller();
      final received = notifications(c);
      await c.load();
      expect(c.loadFailed, isTrue);
      expect(c.isLoading, isFalse);
      expect(c.questions, isEmpty);
      expect(received, hasLength(1));
    });

    test('erreur à la lecture du quiz : échec, questions non demandées',
        () async {
      api.quizFailure = StateError('imprévue');
      final c = controller();
      await c.load();
      expect(c.loadFailed, isTrue);
      expect(c.isLoading, isFalse);
      expect(api.calls, ['quiz 7']);
    });

    for (final (name, quiz) in [
      ('absentes', null),
      ('sans identifiant', Quiz(title: 'Les saisons')),
    ]) {
      // Défaut connu (docs/ROADMAP.md, « Défauts connus ») : comportement actuel.
      test('informations du quiz $name : on joue, aucun score envoyé',
          () async {
        api.quiz = quiz;
        final c = await loaded();
        expect(c.loadFailed, isFalse);
        expect(c.questions, hasLength(3));
        _play(c, [1, 0, 2]);
        expect(c.isCompleted, isTrue);
        expect(c.score, 3);
        expect(api.calls, isEmpty);
      });
    }
  });

  group('réponse', () {
    test('bonne : un point', () async {
      final c = await loaded();
      final received = notifications(c);
      c.selectAnswer(1);
      expect(c.selectedAnswerIndex, 1);
      expect(c.hasAnswered, isTrue);
      expect(c.score, 1);
      expect(received, hasLength(1));
    });

    test('mauvaise : aucun point', () async {
      final c = await loaded();
      c.selectAnswer(0);
      expect(c.selectedAnswerIndex, 0);
      expect(c.hasAnswered, isTrue);
      expect(c.score, 0);
    });

    test('la seconde est ignorée, bonne ou mauvaise', () async {
      final c = await loaded();
      c.selectAnswer(0);
      final received = notifications(c);
      c.selectAnswer(1);
      expect(c.selectedAnswerIndex, 0);
      expect(c.score, 0);

      c.nextQuestion();
      received.clear();
      c.selectAnswer(0);
      c.selectAnswer(0);
      expect(c.score, 1);
      expect(received, hasLength(1));
    });
  });

  group('suite', () {
    test('question suivante : plus de réponse choisie, score gardé', () async {
      final c = await loaded();
      c.selectAnswer(1);
      final received = notifications(c);
      c.nextQuestion();
      expect(c.currentQuestionIndex, 1);
      expect(c.currentQuestion.question, 'Fruit d\'automne ?');
      expect(c.hasAnswered, isFalse);
      expect(c.selectedAnswerIndex, isNull);
      expect(c.score, 1);
      expect(c.isCompleted, isFalse);
      expect(received, hasLength(1));
      expect(api.calls, isEmpty);
    });

    test('la dernière question est reconnue', () async {
      final c = await loaded();
      final seen = <bool>[];
      for (var i = 0; i < 3; i++) {
        seen.add(c.isLastQuestion);
        _play(c, [0]);
      }
      expect(seen, [false, false, true]);
    });
  });

  group('fin', () {
    test('le score part au dernier « suivant », pas avant', () async {
      final c = await loaded();
      _play(c, [1, 1]);
      c.selectAnswer(2);
      expect(c.isCompleted, isFalse);
      expect(api.calls, isEmpty);

      c.nextQuestion();
      expect(c.isCompleted, isTrue);
      expect(c.score, 2);
      await pumpEventQueue();
      expect(api.calls, ['score 7 : 2/3']);
    });

    test('les résultats n attendent pas la réponse du serveur', () async {
      final hold = api.scoreHold = Completer<void>();
      final c = await loaded();
      _play(c, [1, 0]);
      c.selectAnswer(2);
      final received = notifications(c);
      c.nextQuestion();
      expect(c.isCompleted, isTrue);
      expect(api.scores, ['score 7 : 3/3']);
      expect(received, hasLength(1));

      // La réponse ne change rien à l'écran.
      hold.complete();
      await pumpEventQueue();
      expect(received, hasLength(1));
      expect(api.scores, hasLength(1));
    });

    test('le total envoyé est celui des questions gardées', () async {
      api.questions[1] = _q('Mal remplie', ['Pomme', 'Fraise'], correct: null);
      final c = await loaded();
      _play(c, [1, 2]);
      expect(c.isCompleted, isTrue);
      expect(api.scores, ['score 7 : 2/2']);
    });

    test('l identifiant envoyé est celui du quiz lu', () async {
      api.quiz = Quiz(quizId: 12, title: 'Autre');
      final c = await loaded();
      _play(c, [0, 1, 0]);
      expect(api.scores, ['score 12 : 0/3']);
    });

    // Défaut connu (docs/ROADMAP.md, « Défauts connus ») : comportement actuel.
    test('score refusé : résultats affichés, rien n est dit', () async {
      api.saves = false;
      final c = await loaded();
      _play(c, [1, 0, 2]);
      final received = notifications(c);
      await pumpEventQueue();
      expect(c.isCompleted, isTrue);
      expect(c.loadFailed, isFalse);
      expect(received, isEmpty);
      expect(api.scores, hasLength(1));
    });

    // Défaut connu (docs/ROADMAP.md, « Défauts connus ») : comportement actuel.
    test('deux « suivant » d un coup : question sautée, score envoyé deux fois',
        () async {
      final c = await loaded();
      c.selectAnswer(1);
      c.nextQuestion();
      c.nextQuestion();
      expect(c.currentQuestionIndex, 2);

      c.selectAnswer(2);
      c.nextQuestion();
      c.nextQuestion();
      expect(api.scores, ['score 7 : 2/3', 'score 7 : 2/3']);
    });
  });

  group('recommencer', () {
    test('tout repart de zéro, sans rien relire', () async {
      final c = await loaded();
      _play(c, [1, 0, 2]);
      final questions = c.questions;
      api.calls.clear();
      final received = notifications(c);

      c.restart();
      expect(c.isCompleted, isFalse);
      expect(c.currentQuestionIndex, 0);
      expect(c.selectedAnswerIndex, isNull);
      expect(c.hasAnswered, isFalse);
      expect(c.score, 0);
      expect(c.isLoading, isFalse);
      expect(c.questions, same(questions));
      expect(received, hasLength(1));
      await pumpEventQueue();
      expect(api.calls, isEmpty);
    });

    test('finir de nouveau envoie le nouveau score', () async {
      final c = await loaded();
      _play(c, [1, 0, 2]);
      c.restart();
      _play(c, [0, 1, 2]);
      expect(c.isCompleted, isTrue);
      expect(api.scores, ['score 7 : 3/3', 'score 7 : 1/3']);
    });
  });

  group('page fermée', () {
    test('pendant la lecture du quiz : plus aucun avertissement', () async {
      final hold = api.quizHold = Completer<void>();
      final c = QuizController(id: '7', api: api);
      final received = notifications(c);
      final loading = c.load();
      c.dispose();
      hold.complete();
      await loading;
      expect(received, isEmpty);
      expect(c.isLoading, isTrue);
      expect(c.questions, isEmpty);
      expect(api.calls, ['quiz 7', 'questions 7']);
    });

    test('pendant la lecture des questions, qui échoue : de même', () async {
      final hold = api.questionsHold = Completer<void>();
      api.questionsFailure = Exception('panne');
      final c = QuizController(id: '7', api: api);
      final received = notifications(c);
      final loading = c.load();
      await pumpEventQueue();
      c.dispose();
      hold.complete();
      await loading;
      expect(received, isEmpty);
      expect(c.loadFailed, isFalse);
    });

    test('pendant l envoi du score : il n est pas renvoyé', () async {
      final hold = api.scoreHold = Completer<void>();
      final c = QuizController(id: '7', api: api);
      await c.load();
      _play(c, [1, 0, 2]);
      c.dispose();
      hold.complete();
      await pumpEventQueue();
      expect(api.scores, ['score 7 : 3/3']);
    });
  });

  group('la page et son contrôleur', () {
    testWidgets('contrôleur donné : utilisé, puis laissé ouvert',
        (tester) async {
      final c = _ListenedController(id: '7', api: api);
      addTearDown(c.dispose);
      await tester.pumpWidget(
          MaterialApp(home: QuizPage(title: 'Les saisons', controller: c)));
      await tester.pumpAndSettle();
      expect(api.calls, ['quiz 7', 'questions 7']);
      expect(find.text('Légume d\'été\u00a0?'), findsOneWidget);

      c.selectAnswer(0);
      await tester.pump();
      expect(find.text('Question suivante'), findsOneWidget);
      expect(c.isListened, isTrue);

      await tester.pumpWidget(const SizedBox());
      // La page n'écoute plus, et son propriétaire peut encore s'en servir.
      expect(c.isListened, isFalse);
      c.nextQuestion();
      expect(c.currentQuestionIndex, 1);
    });

    testWidgets(
        'sans contrôleur donné : fermée pendant le chargement, elle ferme '
        'le sien', (tester) async {
      final closed = <Object>[];
      void onEvent(ObjectEvent event) {
        if (event is ObjectDisposed && event.object is QuizController) {
          closed.add(event.object);
        }
      }

      FlutterMemoryAllocations.instance.addListener(onEvent);
      addTearDown(
          () => FlutterMemoryAllocations.instance.removeListener(onEvent));
      final account = FakeAccount()
        ..quizzes = [
          {'quiz_id': 7, 'title': 'Les saisons'},
        ]
        ..quizQuestions = [
          fakeQuizQuestion(1, 'Une question', ['Oui', 'Non'], correct: 0),
        ];
      await account.signIn(tester);
      final hold = account.hold = Completer<void>();
      // Si le test échoue avant la fin, la déconnexion n'attend pas sans fin.
      addTearDown(() {
        if (!hold.isCompleted) hold.complete();
      });
      await tester.pumpWidget(
          const MaterialApp(home: QuizPage(id: '7', title: 'Les saisons')));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(closed, isEmpty);

      await tester.pumpWidget(const SizedBox());
      expect(closed, hasLength(1));
      hold.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
