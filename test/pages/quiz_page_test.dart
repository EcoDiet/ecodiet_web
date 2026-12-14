import 'dart:convert';

import 'package:eco_diet_v0/pages/quiz/quiz_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import '../helpers/fake_account.dart';
import '../helpers/screen.dart';

// Le quiz joué du début à la fin, sur un faux Supabase : ce que la personne
// voit, ce qu'elle touche et le score envoyé.

const _devices = [
  ('téléphone', Size(400, 900)),
  ('ordinateur', Size(1400, 1000)),
];

/// Trois questions ; la bonne réponse n'est jamais à la même place.
FakeAccount _account() => FakeAccount()
  ..quizzes = [
    {'quiz_id': 7, 'title': 'Les saisons', 'description': 'Quel mois ?'},
  ]
  ..quizQuestions = [
    fakeQuizQuestion(1, 'Quel légume pousse en été ?', ['Poireau', 'Tomate'],
        correct: 1, explanation: 'La tomate aime la chaleur.'),
    fakeQuizQuestion(
        2, 'Quel fruit se cueille en automne ?', ['Pomme', 'Fraise', 'Cerise'],
        correct: 0),
    fakeQuizQuestion(3, 'Quel légume résiste au gel ?', ['Courgette', 'Chou'],
        correct: 1),
  ];

/// Cinq questions dont la bonne réponse est « Oui n ».
FakeAccount _fiveQuestions() => FakeAccount()
  ..quizzes = [
    {'quiz_id': 7, 'title': 'Les saisons'},
  ]
  ..quizQuestions = [
    for (var i = 1; i <= 5; i++)
      fakeQuizQuestion(i, 'Question numéro $i', ['Oui $i', 'Non $i'],
          correct: 0),
  ];

/// Ouvre le quiz depuis une page « accueil ».
Future<void> _open(WidgetTester tester, FakeAccount account,
    {Size size = const Size(400, 900), bool signedIn = true}) async {
  setScreenSize(tester, size);
  signedIn ? await account.signIn(tester) : account.connect(tester);
  await tester.pumpWidget(MaterialApp(
    // La police de l'app : celle des tests, très large, fausse les mesures.
    theme: ThemeData(textTheme: GoogleFonts.interTextTheme()),
    home: Builder(
      builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
                builder: (_) => const QuizPage(id: '7', title: 'Les saisons')),
          ),
          child: const Text('accueil'),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('accueil'));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String text) =>
    tapAndSettle(tester, find.text(text));

/// Répond à chaque question, puis ouvre les résultats.
Future<void> _play(WidgetTester tester, List<String> answers) async {
  for (final (i, answer) in answers.indexed) {
    await _tap(tester, answer);
    await _tap(tester,
        i < answers.length - 1 ? 'Question suivante' : 'Voir les résultats');
  }
}

/// Réponse annoncée bonne ou mauvaise, à l'œil comme au lecteur d'écran.
Finder _marked(String answer, String verdict) =>
    find.bySemanticsLabel(RegExp('$answer, $verdict réponse'));

final _anyMark = find.bySemanticsLabel(RegExp('(bonne|mauvaise) réponse'));

List<Map<String, dynamic>> _savedScores(FakeAccount account) => [
      for (final write in account.writes)
        if (write.startsWith('POST user_quiz_score '))
          jsonDecode(write.substring('POST user_quiz_score '.length))
              as Map<String, dynamic>,
    ];

void main() {
  testWidgets('chargement : attente, puis la première question',
      (tester) async {
    final account = _account();
    await account.signIn(tester);
    await tester.pumpWidget(
        const MaterialApp(home: QuizPage(id: '7', title: 'Les saisons')));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Aucune question disponible'), findsNothing);

    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    // Espace insécable : le « ? » ne passe jamais seul à la ligne.
    expect(find.text('Quel légume pousse en été\u00a0?'), findsOneWidget);
  });

  for (final (device, size) in _devices) {
    group('sur $device', () {
      testWidgets('première question : titre, numéro et réponses',
          (tester) async {
        await _open(tester, _account(), size: size);
        expect(find.text('Les saisons'), findsOneWidget);
        expect(find.text('Question 1/3'), findsOneWidget);
        expect(find.text('Poireau'), findsOneWidget);
        expect(find.text('Tomate'), findsOneWidget);
        // Rien n'est dévoilé, et on ne passe pas sans répondre.
        expect(_anyMark, findsNothing);
        expect(find.text('La tomate aime la chaleur.'), findsNothing);
        expect(find.text('Question suivante'), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('bonne réponse : signalée, avec l explication',
          (tester) async {
        await _open(tester, _account(), size: size);
        await _tap(tester, 'Tomate');
        expect(_marked('Tomate', 'bonne'), findsOneWidget);
        expect(_anyMark, findsOneWidget);
        expect(find.text('La tomate aime la chaleur.'), findsOneWidget);
        expect(find.text('Question suivante'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('mauvaise réponse : signalée, avec la bonne', (tester) async {
        await _open(tester, _account(), size: size);
        await _tap(tester, 'Poireau');
        expect(_marked('Poireau', 'mauvaise'), findsOneWidget);
        expect(_marked('Tomate', 'bonne'), findsOneWidget);
        expect(find.text('La tomate aime la chaleur.'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('jusqu au bout : questions, score et envoi', (tester) async {
        final account = _account();
        await _open(tester, account, size: size);
        await _tap(tester, 'Tomate');
        await _tap(tester, 'Question suivante');
        expect(find.text('Question 2/3'), findsOneWidget);
        expect(find.text('Quel fruit se cueille en automne\u00a0?'),
            findsOneWidget);
        expect(find.text('Quel légume pousse en été\u00a0?'), findsNothing);
        expect(_anyMark, findsNothing);

        await _tap(tester, 'Fraise');
        await _tap(tester, 'Question suivante');
        expect(find.text('Question 3/3'), findsOneWidget);

        await _tap(tester, 'Chou');
        expect(find.text('Question suivante'), findsNothing);
        expect(_savedScores(account), isEmpty);
        await _tap(tester, 'Voir les résultats');
        expect(find.text('Ton score'), findsOneWidget);
        expect(find.text('2/3'), findsOneWidget);
        expect(find.text('67% de bonnes réponses'), findsOneWidget);
        expect(_savedScores(account), [
          {
            'user_id': fakeAccountId,
            'quiz_id': 7,
            'score': 2,
            'total_questions': 3,
          },
        ]);
        expect(tester.takeException(), isNull);
      });

      testWidgets('recommencer : tout repart de zéro', (tester) async {
        final account = _account();
        await _open(tester, account, size: size);
        await _play(tester, ['Tomate', 'Pomme', 'Chou']);
        expect(find.text('3/3'), findsOneWidget);

        await _tap(tester, 'Recommencer le quiz');
        expect(find.text('Question 1/3'), findsOneWidget);
        expect(_anyMark, findsNothing);
        expect(find.text('Question suivante'), findsNothing);

        await _play(tester, ['Poireau', 'Fraise', 'Chou']);
        expect(find.text('1/3'), findsOneWidget);
        expect([for (final s in _savedScores(account)) s['score']], [3, 1]);
      });

      testWidgets('retour à l accueil depuis les résultats', (tester) async {
        await _open(tester, _account(), size: size);
        await _play(tester, ['Tomate', 'Pomme', 'Chou']);
        await _tap(tester, 'Retour à l\'accueil');
        expect(find.text('accueil'), findsOneWidget);
        expect(find.byType(QuizPage), findsNothing);
      });
    });
  }

  testWidgets('une seule réponse par question', (tester) async {
    await _open(tester, _account());
    await _tap(tester, 'Poireau');
    await _tap(tester, 'Tomate');
    expect(_marked('Poireau', 'mauvaise'), findsOneWidget);
    await _tap(tester, 'Question suivante');
    await _play(tester, ['Pomme', 'Chou']);
    expect(find.text('2/3'), findsOneWidget);
  });

  testWidgets('explication : seulement celle de sa question', (tester) async {
    await _open(tester, _account());
    await _tap(tester, 'Tomate');
    await _tap(tester, 'Question suivante');
    await _tap(tester, 'Pomme');
    expect(_marked('Pomme', 'bonne'), findsOneWidget);
    expect(find.text('La tomate aime la chaleur.'), findsNothing);
    expect(find.text('null'), findsNothing);
  });

  for (final (right, percent, message) in [
    (5, 100, 'Excellent'),
    (4, 80, 'Excellent'),
    (3, 60, 'Bien joué'),
    (2, 40, 'Pas mal'),
    (1, 20, 'Continue d\'apprendre'),
    (0, 0, 'Continue d\'apprendre'),
  ]) {
    testWidgets('score de $right sur 5 : « $message »', (tester) async {
      await _open(tester, _fiveQuestions());
      await _play(tester, [
        for (var i = 1; i <= 5; i++) i <= right ? 'Oui $i' : 'Non $i',
      ]);
      expect(find.text('$right/5'), findsOneWidget);
      expect(find.text('$percent% de bonnes réponses'), findsOneWidget);
      expect(find.textContaining(message), findsOneWidget);
    });
  }

  testWidgets('quitter en cours : demande, puis continue ou ferme',
      (tester) async {
    final account = _account();
    await _open(tester, account);
    await _tap(tester, 'Tomate');
    await tester.tap(find.byTooltip('Quitter le quiz'));
    await tester.pumpAndSettle();
    expect(find.text('Ta progression sera perdue si tu quittes maintenant.'),
        findsOneWidget);

    await _tap(tester, 'Continuer');
    expect(find.text('Question 1/3'), findsOneWidget);
    expect(_marked('Tomate', 'bonne'), findsOneWidget);

    await tester.tap(find.byTooltip('Quitter le quiz'));
    await tester.pumpAndSettle();
    await _tap(tester, 'Quitter');
    expect(find.text('accueil'), findsOneWidget);
    expect(find.byType(QuizPage), findsNothing);
    expect(_savedScores(account), isEmpty);
  });

  testWidgets('sans compte : on joue, aucun score envoyé', (tester) async {
    final account = _account();
    await _open(tester, account, signedIn: false);
    await _play(tester, ['Tomate', 'Pomme', 'Chou']);
    expect(find.text('3/3'), findsOneWidget);
    expect(account.writes, isEmpty);
  });

  testWidgets('questions illisibles : le dit, sous le titre du quiz',
      (tester) async {
    await _open(tester, _account()..quizQuestionsReadable = false);
    expect(find.text('Les saisons'), findsOneWidget);
    expect(find.text('Le quiz n\'a pas pu être chargé.'), findsOneWidget);
    expect(find.text('Réessaie dans quelques instants.'), findsOneWidget);
    expect(find.text('Aucune question disponible'), findsNothing);

    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    expect(find.text('accueil'), findsOneWidget);
    expect(find.byType(QuizPage), findsNothing);
  });

  testWidgets('réponse : annoncée une seule fois, avec son verdict',
      (tester) async {
    final handle = tester.ensureSemantics();
    await _open(tester, _account());
    expect(find.bySemanticsLabel('Question 1 sur 3'), findsOneWidget);
    expect(find.bySemanticsLabel('Tomate'), findsOneWidget);
    await _tap(tester, 'Tomate');
    expect(find.bySemanticsLabel('Tomate, bonne réponse'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('question suivante : ouverte en haut, même après avoir défilé',
      (tester) async {
    await _open(tester, _account(), size: const Size(320, 300));
    await _tap(tester, 'Poireau');
    await tester.drag(
        find.byType(SingleChildScrollView), const Offset(0, -400));
    await tester.pumpAndSettle();
    ScrollPosition position() =>
        tester.state<ScrollableState>(find.byType(Scrollable)).position;
    expect(position().pixels, greaterThan(0));

    await tester.tap(find.text('Question suivante'));
    await tester.pumpAndSettle();
    expect(find.text('Question 2/3'), findsOneWidget);
    expect(position().maxScrollExtent, greaterThan(0));
    expect(position().pixels, 0);
  });

  testWidgets('question jouée : les réponses ne réagissent plus au doigt',
      (tester) async {
    await _open(tester, _account());
    InkWell card(String answer) => tester.widget<InkWell>(
        find.ancestor(of: find.text(answer), matching: find.byType(InkWell)));
    expect(card('Poireau').hoverColor, isNull);

    await _tap(tester, 'Tomate');
    for (final answer in ['Poireau', 'Tomate']) {
      expect(card(answer).hoverColor, Colors.transparent);
      expect(card(answer).highlightColor, Colors.transparent);
      expect(card(answer).splashColor, Colors.transparent);
      // Toujours atteinte au clavier : sinon le focus sauterait ailleurs.
      expect(card(answer).onTap, isNotNull);
    }
  });

  for (final (device, size) in [
    ('petit téléphone', const Size(320, 480)),
    ('tablette couchée', const Size(800, 360)),
  ]) {
    testWidgets('textes longs et doublés, $device : rien ne déborde',
        (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      const long = 'Une réponse particulièrement longue, avec des détails';
      final account = FakeAccount()
        ..quizzes = [
          {'quiz_id': 7, 'title': 'Les saisons'},
        ]
        ..quizQuestions = [
          fakeQuizQuestion(1, 'Quel légume pousse en été dans le potager ?',
              ['$long A', '$long B', '$long C'],
              correct: 1, explanation: long * 4),
        ];
      await _open(tester, account, size: size);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('$long A'));
      await _tap(tester, '$long A');
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('Quitter le quiz'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await _tap(tester, 'Continuer');

      await _tap(tester, 'Voir les résultats');
      expect(find.text('0/1'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('question sans bonne réponse : écartée', (tester) async {
    final account = _account();
    account.quizQuestions[1] = fakeQuizQuestion(
        2, 'Question mal remplie', ['Pomme', 'Fraise'],
        correct: null);
    await _open(tester, account);
    expect(find.text('Question 1/2'), findsOneWidget);
    await _play(tester, ['Tomate', 'Chou']);
    expect(find.text('2/2'), findsOneWidget);
  });

  // Aucun projet Supabase n'est branché : pas de question à montrer.
  group('sans Supabase', () {
    Future<void> show(WidgetTester tester, QuizPage page) async {
      await tester.pumpWidget(MaterialApp(home: page));
      await tester.pumpAndSettle();
    }

    testWidgets('titre reçu de la page précédente : affiché', (tester) async {
      await show(tester, const QuizPage(id: '1', title: 'Quiz Test'));
      expect(find.text('Quiz Test'), findsWidgets);
    });

    testWidgets('quiz sans question : le dit', (tester) async {
      await show(tester, const QuizPage(id: '999', title: 'Quiz Vide'));
      expect(find.text('Aucune question disponible'), findsOneWidget);
      // Rien derrière cette page : pas de bouton qui ne mènerait nulle part.
      expect(find.byTooltip('Retour'), findsNothing);
    });

    testWidgets('ouvert sans argument : titre « Quiz », aucune question',
        (tester) async {
      await show(tester, const QuizPage());
      expect(find.text('Quiz'), findsWidgets);
      expect(find.text('Aucune question disponible'), findsOneWidget);
    });
  });
}
