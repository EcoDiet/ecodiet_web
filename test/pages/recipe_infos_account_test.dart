import 'package:eco_diet_v0/pages/recipe_infos/recipe_infos_page.dart';
import 'package:eco_diet_v0/rules/carbon_calculator.dart';
import 'package:eco_diet_v0/rules/goal_fit.dart';
import 'package:eco_diet_v0/rules/nutrition_calculator.dart';
import 'package:eco_diet_v0/services/ecodiet_api.dart';
import 'package:eco_diet_v0/services/favorites_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import '../helpers/fake_account.dart';
import '../helpers/screen.dart';

// La fiche recette avec un vrai compte simulé : avis et objectif.

const _phone = Size(390, 844);
const _computer = Size(1280, 800);
const _devices = [('téléphone', _phone), ('ordinateur', _computer)];

FakeAccount _account() => FakeAccount()
  ..publicProfile = {'user_id': fakeAccountId, 'pseudo': 'camille'}
  ..recipeDetails = [fakeRecipeDetailsRow()]
  ..ratingStats = {'nb_notes': 2, 'somme_notes': 9, 'nb_commentaires': 2}
  ..comments = [
    fakeComment(1, 'Très bon.'),
    fakeComment(2, 'Moi aussi.', author: fakeAccountId, pseudo: 'camille'),
  ];

Future<void> _open(WidgetTester tester, FakeAccount account, Size size,
    {bool signedIn = true}) async {
  setScreenSize(tester, size);
  await account.signIn(tester);
  if (!signedIn) await tester.runAsync(EcoDietApi().logout);
  FavoritesService().clear();
  await tester.pumpWidget(MaterialApp(
    theme: ThemeData(textTheme: GoogleFonts.interTextTheme()),
    home: const RecipeInfosPage(id: 'r1'),
    onGenerateRoute: (settings) => MaterialPageRoute<void>(
      builder: (_) => Scaffold(
          body: Text('page ${settings.name} ${settings.arguments ?? ''}')),
    ),
  ));
  await tester.pumpAndSettle();
}

/// Tourne l'appareil : la fiche passe d'une mise en page à l'autre.
Future<void> _rotate(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size == _phone ? _computer : _phone;
  await tester.pump();
}

void main() {
  for (final (device, size) in _devices) {
    group('avis, $device', () {
      testWidgets('moyenne, sa note et les commentaires', (tester) async {
        await _open(tester, _account()..myRating = 4, size);
        expect(find.text('Avis'), findsOneWidget);
        expect(find.text('4,5'), findsOneWidget);
        expect(find.text('· 2 notes'), findsOneWidget);
        expect(find.text('Ta note :'), findsOneWidget);
        expect(find.byTooltip('Retirer ma note'), findsOneWidget);
        expect(find.text('touche ta note pour la retirer'), findsOneWidget);
        expect(find.text('Commentaires (2)'), findsOneWidget);
        expect(find.text('@lea'), findsOneWidget);
        expect(find.text('Très bon.'), findsOneWidget);
        expect(find.text('03/11/2026'), findsNWidgets(2));
        expect(tester.takeException(), isNull);
      });

      testWidgets('sans avis : le dit', (tester) async {
        await _open(
            tester,
            _account()
              ..ratingStats = null
              ..comments = [],
            size);
        expect(find.text('Pas encore de note.'), findsOneWidget);
        expect(find.text('Commentaires (0)'), findsOneWidget);
        expect(find.text('Aucun commentaire pour le moment.'), findsOneWidget);
      });

      testWidgets('noter, puis retirer sa note', (tester) async {
        final account = _account();
        await _open(tester, account, size);
        await tapAndSettle(tester, find.byTooltip('3 étoiles'));
        expect(account.writes,
            ['POST noter_recette {"p_recette_id":"r1","p_note":3}']);
        expect(find.text('4,0'), findsOneWidget);
        expect(find.text('· 3 notes'), findsOneWidget);

        await tapAndSettle(tester, find.byTooltip('Retirer ma note'));
        expect(account.writes.last,
            'POST noter_recette {"p_recette_id":"r1","p_note":null}');
        expect(find.text('· 2 notes'), findsOneWidget);
        expect(find.byTooltip('Retirer ma note'), findsNothing);
      });

      testWidgets('note refusée : le message de la base, rien ne change',
          (tester) async {
        await _open(tester, _account()..reviewRefusal = 'Trop de notes.', size);
        await tapAndSettle(tester, find.byTooltip('3 étoiles'));
        expect(find.text('Trop de notes.'), findsOneWidget);
        expect(find.text('· 2 notes'), findsOneWidget);
      });

      testWidgets('commenter : publié en tête, champ vidé', (tester) async {
        final account = _account();
        await _open(tester, account, size);
        // Rien à envoyer : le bouton est inactif.
        await tapAndSettle(tester, find.byTooltip('Publier le commentaire'));
        expect(account.writes, isEmpty);

        await tester.enterText(find.byType(TextField), ' À refaire ! ');
        await tester.pump();
        await tapAndSettle(tester, find.byTooltip('Publier le commentaire'));
        expect(account.writes, [
          'POST commenter {"p_recette_id":"r1","p_texte":"À refaire !"}',
        ]);
        expect(find.text('À refaire !'), findsOneWidget);
        expect(find.text('Commentaires (3)'), findsOneWidget);
        expect(
            tester.widget<TextField>(find.byType(TextField)).controller!.text,
            isEmpty);
      });

      testWidgets('commentaire refusé : message, texte gardé', (tester) async {
        await _open(
            tester, _account()..reviewRefusal = 'Trop de commentaires.', size);
        await tester.enterText(find.byType(TextField), 'À refaire !');
        await tester.pump();
        await tapAndSettle(tester, find.byTooltip('Publier le commentaire'));
        expect(find.text('Trop de commentaires.'), findsOneWidget);
        expect(find.text('À refaire !'), findsOneWidget);
        expect(find.text('Commentaires (2)'), findsOneWidget);
      });

      testWidgets('commenter sans pseudo : à choisir d abord', (tester) async {
        final account = _account()..publicProfile = null;
        await _open(tester, account, size);
        await tester.enterText(find.byType(TextField), 'À refaire !');
        await tester.pump();
        await tapAndSettle(tester, find.byTooltip('Publier le commentaire'));
        expect(find.text('Choisis un pseudo : il signera tes commentaires.'),
            findsOneWidget);
        expect(account.writes, isEmpty);
      });

      testWidgets('supprimer son commentaire : confirmation', (tester) async {
        final account = _account();
        await _open(tester, account, size);
        await tapAndSettle(
            tester, find.byTooltip('Options du commentaire').last);
        expect(find.text('Signaler'), findsNothing);
        await tapAndSettle(tester, find.text('Supprimer'));
        expect(find.text('Supprimer le commentaire ?'), findsOneWidget);
        expect(find.text('Ton commentaire sera supprimé définitivement.'),
            findsOneWidget);
        await tapAndSettle(tester, find.text('Annuler'));
        expect(account.writes, isEmpty);

        await tapAndSettle(
            tester, find.byTooltip('Options du commentaire').last);
        await tapAndSettle(tester, find.text('Supprimer'));
        await tapAndSettle(tester, find.text('Supprimer'));
        expect(account.writes, hasLength(1));
        expect(find.text('Moi aussi.'), findsNothing);
        expect(find.text('Commentaires (1)'), findsOneWidget);
      });

      testWidgets('signaler : un motif, puis « Déjà signalé »', (tester) async {
        final account = _account();
        await _open(tester, account, size);
        await tapAndSettle(
            tester, find.byTooltip('Options du commentaire').first);
        expect(find.text('Supprimer'), findsNothing);
        await tapAndSettle(tester, find.text('Signaler'));
        expect(find.text('Pourquoi signales-tu le commentaire de @lea ?'),
            findsOneWidget);
        await tapAndSettle(tester, find.text('Signaler'));
        expect(account.writes, isEmpty, reason: 'aucun motif choisi');
        await tapAndSettle(tester, find.text('Hors sujet'));
        await tapAndSettle(tester, find.text('Signaler'));
        expect(account.writes, [
          'POST signaler_commentaire '
              '{"p_commentaire_id":1,"p_motif":"hors_sujet"}',
        ]);
        expect(find.textContaining('Merci : le commentaire est signalé.'),
            findsOneWidget);
        await tapAndSettle(
            tester, find.byTooltip('Options du commentaire').first);
        expect(find.text('Déjà signalé'), findsOneWidget);
      });

      testWidgets('sa recette : pas de note, peut supprimer un commentaire',
          (tester) async {
        final account = _account()
          ..recipeDetails = [fakeRecipeDetailsRow(author: fakeAccountId)];
        await _open(tester, account, size);
        expect(
            find.text("C'est ta recette : les autres membres la notent et la "
                'commentent.'),
            findsOneWidget);
        expect(find.byTooltip('3 étoiles'), findsNothing);
        await tapAndSettle(
            tester, find.byTooltip('Options du commentaire').first);
        expect(find.text('Signaler'), findsOneWidget);
        await tapAndSettle(tester, find.text('Supprimer'));
        expect(
            find.text('Le commentaire de @lea sera supprimé définitivement de '
                'ta recette.'),
            findsOneWidget);
      });

      testWidgets('commentaire masqué : dit, et pas compté', (tester) async {
        await _open(
            tester,
            _account()
              ..comments = [
                fakeComment(1, 'Très bon.'),
                fakeComment(2, 'Hum.',
                    author: fakeAccountId, pseudo: 'camille', hidden: true),
              ],
            size);
        expect(find.text('Commentaires (1)'), findsOneWidget);
        expect(
            find.text('Masqué après plusieurs signalements : toi seul le '
                'vois.'),
            findsOneWidget);
      });

      testWidgets('auteur d un commentaire : ouvre son profil', (tester) async {
        await _open(tester, _account(), size);
        await tapAndSettle(tester, find.text('@lea'));
        expect(find.text('page /user {id: lea}'), findsOneWidget);
      });

      testWidgets('avis illisibles : message, le reste de la fiche s affiche',
          (tester) async {
        await _open(tester, _account()..reviewsReadable = false, size);
        expect(find.textContaining('indisponibles : vérifie ta connexion.'),
            findsOneWidget);
        expect(find.byTooltip('3 étoiles'), findsNothing);
        expect(find.text('Ingrédients'), findsOneWidget);
      });

      testWidgets('avis illisibles, puis « Réessayer »', (tester) async {
        final account = _account()..reviewsReadable = false;
        await _open(tester, account, size);
        account.reviewsReadable = true;
        await tapAndSettle(tester, find.text('Réessayer'));
        expect(find.text('Très bon.'), findsOneWidget);
        expect(find.byTooltip('3 étoiles'), findsOneWidget);
        expect(find.text('Réessayer'), findsNothing);
      });

      testWidgets('appareil tourné : le commentaire en cours reste',
          (tester) async {
        final account = _account();
        await _open(tester, account, size);
        await tester.ensureVisible(find.byType(TextField));
        await tester.enterText(find.byType(TextField), 'À refaire !');
        await _rotate(tester, size);
        expect(find.byType(CircularProgressIndicator), findsNothing,
            reason: 'avis déjà lus');
        await tester.pumpAndSettle();
        expect(find.text('À refaire !'), findsOneWidget);
        await tapAndSettle(tester, find.byTooltip('Publier le commentaire'));
        expect(account.writes, hasLength(1));
        expect(tester.takeException(), isNull);
      });

      testWidgets(
          'appareil tourné pendant la confirmation : « Supprimer » '
          'supprime', (tester) async {
        final account = _account();
        await _open(tester, account, size);
        await tapAndSettle(
            tester, find.byTooltip('Options du commentaire').last);
        await tapAndSettle(tester, find.text('Supprimer'));
        await _rotate(tester, size);
        await tester.pumpAndSettle();
        await tapAndSettle(tester, find.text('Supprimer'));
        expect(account.writes, hasLength(1));
        expect(find.text('Moi aussi.'), findsNothing);
      });

      testWidgets('auteur d un commentaire : facile à toucher, bien annoncé',
          (tester) async {
        final semantics = tester.ensureSemantics();
        await _open(tester, _account(), size);
        final author = find.bySemanticsLabel('Profil de @lea, 03/11/2026');
        await tester.ensureVisible(find.text('@lea'));
        await tester.pumpAndSettle();
        expect(
            tester.getSemantics(author),
            matchesSemantics(
                label: 'Profil de @lea, 03/11/2026',
                isButton: true,
                isFocusable: true,
                hasTapAction: true,
                hasFocusAction: true));
        // Juste au-dessus du pseudo, dans la zone de 44 points.
        await tester
            .tapAt(tester.getCenter(find.text('@lea')) - const Offset(0, 20));
        await tester.pumpAndSettle();
        expect(find.text('page /user {id: lea}'), findsOneWidget);
        semantics.dispose();
      });

      testWidgets('sans compte : lire, et de quoi se connecter',
          (tester) async {
        final account = _account();
        await _open(tester, account, size, signedIn: false);
        expect(find.text('Très bon.'), findsOneWidget);
        expect(find.text('Noter :'), findsOneWidget);
        expect(find.byTooltip('Options du commentaire'), findsNothing);
        await tapAndSettle(tester, find.byTooltip('3 étoiles'));
        expect(find.text('Connecte-toi pour noter cette recette.'),
            findsOneWidget);
        expect(account.writes, isEmpty);
        expect(
            find.text('Connecte-toi pour noter et commenter.'), findsOneWidget);
        await tapAndSettle(tester, find.text('Se connecter'));
        expect(find.textContaining('page /login'), findsOneWidget);
      });

      testWidgets(
          'connexion depuis la fiche, puis retour : sa note et ses '
          'dossiers', (tester) async {
        final account = _account()
          ..myRating = 4
          ..state = {
            'folders': [fakeFolder(1, 'Apéros', 0xFF1B5E20)],
          };
        await _open(tester, account, size, signedIn: false);
        expect(find.text('Pour ton objectif'), findsNothing);
        await tapAndSettle(tester, find.text('Se connecter'));
        await tester.runAsync(() => EcoDietApi()
            .login(email: 'camille@exemple.fr', password: 'secret123'));
        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        await tester.pumpAndSettle();
        expect(find.text('Pour ton objectif'), findsOneWidget);
        expect(find.byTooltip('Retirer ma note'), findsOneWidget);
        await tapAndSettle(tester, find.text('Ajouter à un dossier'));
        expect(find.text('Apéros'), findsOneWidget);
        expect(find.text('Aucun dossier créé'), findsNothing);
      });
    });

    group('objectif, $device', () {
      setUpAll(() async {
        await CarbonCalculator.load();
        await NutritionCalculator.load();
      });

      testWidgets('verdict, raisons et changement', (tester) async {
        final account = _account();
        await _open(tester, account, size);
        expect(find.text('Pour ton objectif'), findsOneWidget);
        expect(find.text('Manger équilibré'), findsOneWidget);
        expect(find.textContaining('Repères : '), findsOneWidget);
        expect(find.textContaining('pas un conseil médical'), findsOneWidget);

        await tapAndSettle(tester, find.byTooltip("Changer d'objectif"));
        await tapAndSettle(tester, find.text('Prendre de la masse'));
        expect(currentGoal.value, UserGoal.gainMuscle);
        expect(find.text('Prendre de la masse'), findsOneWidget);
      });

      testWidgets('pas encore d objectif : invitation', (tester) async {
        await _open(tester, _account()..user.remove('objectif'), size);
        expect(
            find.text('Choisis ton objectif pour savoir si cette recette te '
                'convient.'),
            findsOneWidget);
        await tapAndSettle(tester, find.text('Choisir'));
        expect(find.text('Mon objectif'), findsOneWidget);
      });

      testWidgets('scores : le détail se déplie', (tester) async {
        await _open(tester, _account(), size);
        expect(find.text('Pour 100 g'), findsNothing);
        await tapAndSettle(tester, find.text('Score santé'));
        for (final text in ['Pour 100 g', 'Par portion', 'Énergie', 'Sel']) {
          expect(find.text(text), findsOneWidget, reason: text);
        }
        await tapAndSettle(tester, find.text('Vitamines et minéraux'));
        expect(
            find.text('Une portion apporte, en part des besoins quotidiens :'),
            findsOneWidget);
        await tapAndSettle(tester, find.text('Score santé'));
        expect(find.text('Pour 100 g'), findsNothing);
        expect(tester.takeException(), isNull);
      });
    });
  }
}
