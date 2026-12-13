import 'dart:async';

import 'package:eco_diet_v0/models/recipe.dart';
import 'package:eco_diet_v0/models/taste_profile.dart';
import 'package:eco_diet_v0/models/user.dart';
import 'package:eco_diet_v0/pages/profile/profile_controller.dart';
import 'package:eco_diet_v0/pages/profile/profile_page.dart';
import 'package:eco_diet_v0/services/ecodiet_api.dart';
import 'package:eco_diet_v0/services/supabase_account.dart'
    show AccountException;
import 'package:eco_diet_v0/utils/current_tab.dart';
import 'package:eco_diet_v0/utils/text_labels.dart'
    show countLabel, notSavedMessage;
import 'package:eco_diet_v0/widgets/app_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Fausse API : seules les méthodes utilisées par le profil sont simulées.
class _FakeApi implements EcoDietApi {
  _FakeApi({this.user, this.failLoad = false});

  User? user;
  final bool failLoad;
  final List<UserFolder> folders = [
    UserFolder(folderId: 1, userId: 'u', label: 'Favoris', color: Colors.red),
    UserFolder(
        folderId: 2,
        userId: 'u',
        label: 'Rapides',
        color: Colors.blue,
        recipeCount: 3),
  ];
  final List<String> calls = [];

  /// Couleur du dernier dossier créé ou modifié.
  int? savedColor;
  int loads = 0;
  int favoriteCount = 5;
  TasteProfile? taste;
  bool failTaste = false;

  @override
  User? get currentUser => user;

  @override
  Future<List<UserFolder>> getFolders() async {
    loads++;
    if (failLoad) throw Exception('panne');
    return List.of(folders);
  }

  UserPreferences prefs = const UserPreferences(diet: 'Végétarien');

  /// Vrai si ni le serveur ni l'appareil ne donnent les préférences.
  bool failPrefs = false;

  @override
  Future<UserPreferences> getUserPreferences() async {
    if (failPrefs) throw const AccountException('illisible');
    return prefs;
  }

  @override
  Future<bool> saveUserPreferences(
      {required String? diet,
      required Set<String> allergies,
      bool dietChanged = true,
      bool allergiesChanged = true}) async {
    calls.add('prefs $diet ${(allergies.toList()..sort()).join(',')}'
        '${dietChanged ? '' : ' (régime inchangé)'}'
        '${allergiesChanged ? '' : ' (allergies inchangées)'}');
    prefs = UserPreferences(diet: diet, allergies: allergies);
    return user != null;
  }

  @override
  Future<ApiResult<User>> updateProfile(
      {String? lastName, String? firstName}) async {
    calls.add('name $firstName $lastName');
    user = User(email: user!.email, firstName: firstName, lastName: lastName);
    return ApiResult.success(user!);
  }

  /// Faux si le serveur refuse les envois.
  bool saves = true;

  @override
  Future<List<RecipePreview>> getFavorites() async => [
        for (var i = 0; i < favoriteCount; i++)
          RecipePreview(
              recipeId: '$i',
              title: 'R$i',
              photo: '',
              durationMinutes: 10,
              timeBinId: 0),
      ];

  @override
  Future<ApiResult<UserFolder>> createFolder(
      {required String label, int colorValue = 0xFFF4A259}) async {
    calls.add('create $label');
    savedColor = colorValue;
    final folder = UserFolder(
        folderId: 3, userId: 'u', label: label, color: Color(colorValue));
    folders.add(folder);
    return saves ? ApiResult.success(folder) : ApiResult.error('panne');
  }

  @override
  Future<bool> updateFolder(int folderId,
      {String? newLabel, int? colorValue}) async {
    calls.add('update $folderId $newLabel');
    savedColor = colorValue;
    return saves;
  }

  @override
  Future<bool> deleteFolder(int folderId) async {
    calls.add('delete $folderId');
    folders.removeWhere((f) => f.folderId == folderId);
    return saves;
  }

  @override
  Future<void> logout() async {
    calls.add('logout');
    await holdLogout?.future;
  }

  /// Déconnexion retenue tant que ce `Completer` n'est pas terminé.
  Completer<void>? holdLogout;

  @override
  Future<TasteProfile?> getTasteProfile() async {
    if (failTaste) throw Exception('profil de goûts illisible');
    return taste;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

void main() {
  group('affichage du profil', () {
    test('nom : prénom et nom, sinon début de l e-mail', () {
      expect(profileDisplayName(null), 'Utilisateur');
      expect(
          profileDisplayName(
              User(email: 'a@b.fr', firstName: ' Ana ', lastName: 'Lopez')),
          'Ana Lopez');
      expect(profileDisplayName(User(email: 'jean.d@b.fr')), 'jean.d');
      expect(profileDisplayName(User(email: '  ')), 'Utilisateur');
    });

    test('e-mail et initiale par défaut', () {
      expect(profileDisplayEmail(null), 'utilisateur@ecodiet.fr');
      expect(avatarLetter('ana'), 'A');
      expect(avatarLetter(''), 'U');
    });

    test('accord des compteurs', () {
      expect(countLabel(1, 'recette'), '1 recette');
      expect(countLabel(0, 'dossier'), '0 dossier');
      expect(countLabel(3, 'favori'), '3 favoris');
    });
  });

  test('charge dossiers, préférences et nombre de favoris', () async {
    final c = ProfileController(api: _FakeApi(user: User(email: 'ana@b.fr')));
    await c.load();

    expect(c.folders, hasLength(2));
    expect(c.favoriteCount, 5);
    expect(c.profileTag, 'Végétarien');
    expect(c.displayName, 'ana');
    expect(c.avatar, 'A');
    // Un dossier nommé « Favoris » est un dossier comme un autre : il
    // compte ses propres recettes, pas les favoris.
    expect(c.folders.map((f) => f.recipeCount), [0, 3]);
    c.dispose();
  });

  test('« Mes goûts » : profil de goûts détecté, erreur sans effet', () async {
    final api = _FakeApi(user: User(email: 'ana@b.fr'));
    final c = ProfileController(api: api);
    await c.load();
    expect(c.hasTasteProfile, isFalse);

    api.taste = const TasteProfile(votes: [SwipeVote('r1', SwipeVerdict.like)]);
    await c.load();
    expect(c.hasTasteProfile, isTrue);

    // Une lecture en échec ne vide pas le reste du profil.
    api.failTaste = true;
    await c.load();
    expect(c.folders, hasLength(2));
    expect(c.hasTasteProfile, isTrue);

    c.dispose();
  });

  test('un échec de chargement garde l état précédent', () async {
    final c = ProfileController(api: _FakeApi(failLoad: true));
    await c.load();

    expect(c.folders, isEmpty);
    expect(c.profileTag, 'Aucune préférence');
    c.dispose();
  });

  test('créer, modifier, supprimer : appel API puis rechargement', () async {
    final api = _FakeApi();
    final c = ProfileController(api: api);
    await c.load();

    expect(await c.createFolder('Desserts', Colors.pink.toARGB32()), isTrue);
    expect(c.folders.map((f) => f.label), contains('Desserts'));

    expect(
        await c.updateFolder(c.folders[1], 'Express', Colors.green.toARGB32()),
        isTrue);
    expect(await c.deleteFolder(c.folders[1]), isTrue);

    expect(api.calls, ['create Desserts', 'update 2 Express', 'delete 2']);
    expect(api.loads, 4);
    expect(c.folders.map((f) => f.folderId), isNot(contains(2)));
    c.dispose();
  });

  test('envoi refusé : l action le signale, la liste est relue', () async {
    final api = _FakeApi()..saves = false;
    final c = ProfileController(api: api);
    await c.load();

    expect(await c.createFolder('Desserts', Colors.pink.toARGB32()), isFalse);
    expect(
        await c.updateFolder(c.folders[1], 'Express', Colors.green.toARGB32()),
        isFalse);
    expect(await c.deleteFolder(c.folders[1]), isFalse);
    expect(api.loads, 4);
    c.dispose();
  });

  group('ProfilePage', () {
    Future<_FakeApi> pumpPage(WidgetTester tester, Size size) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final api = _FakeApi(user: User(email: 'ana@b.fr', firstName: 'Ana'));
      await tester.pumpWidget(MaterialApp(
        home: ProfilePage(controller: ProfileController(api: api)),
        routes: {
          '/login': (_) => const Text('page login'),
          '/folder': (context) => TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('fermer dossier'),
              ),
        },
      ));
      await tester.pumpAndSettle();
      return api;
    }

    testWidgets('desktop : bannière, dossiers et préférences', (tester) async {
      await pumpPage(tester, const Size(1400, 900));

      expect(find.text('Ana'), findsOneWidget);
      expect(find.text('5 favoris'), findsOneWidget);
      expect(find.text('2 dossiers'), findsOneWidget);
      expect(find.text('0 recette'), findsOneWidget,
          reason:
              'le dossier « Favoris » compte ses recettes, pas les favoris');
      expect(find.text('5 recettes'), findsNothing);
      expect(find.text('3 recettes'), findsOneWidget);
      expect(find.text('Régime'), findsOneWidget);
    });

    testWidgets('desktop : création d un dossier via la boîte de dialogue',
        (tester) async {
      final api = await pumpPage(tester, const Size(1400, 900));

      await tester.tap(find.text('Nouveau dossier'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Créer'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppDialog, 'Nouveau dossier'), findsOneWidget,
          reason: 'nom vide : la boîte reste ouverte');

      await tester.enterText(find.byType(TextField), 'Desserts');
      await tester.tap(find.text('Créer'));
      await tester.pumpAndSettle();

      expect(api.calls, ['create Desserts']);
      expect(find.text('Desserts'), findsOneWidget);
    });

    for (final (device, size) in [
      ('ordinateur', const Size(1400, 900)),
      ('téléphone', const Size(400, 900)),
    ]) {
      final phone = size.width < 768;

      /// Téléphone : bouton « + ». Ordinateur : « Nouveau dossier ».
      Future<void> openCreation(WidgetTester tester) async {
        await tester.tap(phone
            ? find.byTooltip('Créer un dossier')
            : find.text('Nouveau dossier'));
        await tester.pumpAndSettle();
        expect(
            find.widgetWithText(AppDialog, 'Nouveau dossier'), findsOneWidget);
      }

      testWidgets('$device : créer un dossier, nom et couleur', (tester) async {
        final api = await pumpPage(tester, size);
        await openCreation(tester);
        expect(find.text('Ex: Mes recettes rapides'), findsOneWidget);
        expect(find.bySemanticsLabel('Bleu, sélectionné'), findsOneWidget);
        await tester.tap(find.text('Annuler'));
        await tester.pumpAndSettle();
        expect(api.calls, isEmpty);

        await openCreation(tester);
        await tester.enterText(find.byType(TextField), '  Desserts ');
        await tester.tap(find.bySemanticsLabel('Violet'));
        await tester.pumpAndSettle();
        expect(find.bySemanticsLabel('Violet, sélectionné'), findsOneWidget);
        await tester.tap(find.text('Créer'));
        await tester.pumpAndSettle();
        expect(api.calls, ['create Desserts']);
        expect(api.savedColor, Colors.purple.toARGB32());
        expect(find.text('Desserts'), findsOneWidget);
      });

      testWidgets('$device : modifier un dossier, nom et couleur proposés',
          (tester) async {
        final api = await pumpPage(tester, size);
        await tester.tap(find.byIcon(Icons.more_horiz).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Modifier'));
        await tester.pumpAndSettle();
        expect(find.text('Modifier le dossier'), findsOneWidget);
        expect(find.widgetWithText(TextField, 'Favoris'), findsOneWidget);
        expect(find.bySemanticsLabel('Rouge, sélectionné'), findsOneWidget);

        await tester.enterText(find.byType(TextField), 'Express');
        await tester.tap(find.text('Enregistrer'));
        await tester.pumpAndSettle();
        expect(api.calls, ['update 1 Express']);
        expect(api.savedColor, Colors.red.toARGB32());
      });

      testWidgets('$device : dossier refusé par le serveur, le message le dit',
          (tester) async {
        final api = await pumpPage(tester, size);
        api.saves = false;
        await openCreation(tester);
        await tester.enterText(find.byType(TextField), 'Desserts');
        await tester.tap(find.text('Créer'));
        await tester.pumpAndSettle();
        expect(find.text(notSavedMessage), findsOneWidget);
      });
    }

    testWidgets('mobile : suppression confirmée depuis le menu',
        (tester) async {
      final api = await pumpPage(tester, const Size(400, 900));

      await tester.tap(find.byIcon(Icons.more_horiz).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Supprimer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Supprimer').last);
      await tester.pumpAndSettle();

      expect(api.calls, ['delete 2']);
      expect(find.text('Rapides'), findsNothing);
    });

    testWidgets('un dossier nommé « Favoris » se supprime comme les autres',
        (tester) async {
      final api = await pumpPage(tester, const Size(400, 900));

      expect(find.byIcon(Icons.more_horiz), findsNWidgets(2));
      expect(find.byIcon(Icons.favorite), findsNothing,
          reason: 'icône de dossier, pas de cœur');
      await tester.tap(find.byIcon(Icons.more_horiz).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Supprimer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Supprimer').last);
      await tester.pumpAndSettle();

      expect(api.calls, ['delete 1']);
    });

    testWidgets('retour d un dossier : compteurs rechargés', (tester) async {
      final api = await pumpPage(tester, const Size(1400, 900));
      expect(find.text('5 favoris'), findsOneWidget);

      await tester.tap(find.text('Rapides'));
      await tester.pumpAndSettle();
      api.favoriteCount = 1; // favori retiré depuis le dossier ou une recette
      await tester.tap(find.text('fermer dossier'));
      await tester.pumpAndSettle();

      expect(find.text('1 favori'), findsOneWidget);
    });

    testWidgets('déconnexion puis retour à la page de connexion',
        (tester) async {
      final api = await pumpPage(tester, const Size(1400, 900));

      await tester.tap(find.text('Déconnexion'));
      await tester.pumpAndSettle();

      expect(api.calls, ['logout']);
      expect(find.text('page login'), findsOneWidget);
    });

    /// Ouvre le profil par-dessus une autre page, puis touche « Déconnexion ».
    Future<(_FakeApi, NavigatorState)> logoutOverAnotherPage(
        WidgetTester tester,
        {Completer<void>? hold}) async {
      final api = _FakeApi(user: User(email: 'ana@b.fr', firstName: 'Ana'))
        ..holdLogout = hold;
      currentTab.value = AppTab.profile.index;
      addTearDown(() => currentTab.value = AppTab.home.index);
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: const Text('page dessous'),
        routes: {
          '/login': (_) => const Scaffold(
              body: Column(children: [Text('page login'), TextField()])),
          '/profile': (_) =>
              ProfilePage(controller: ProfileController(api: api)),
        },
      ));
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      unawaited(navigator.pushNamed('/profile'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Déconnexion'));
      await tester.pumpAndSettle();
      return (api, navigator);
    }

    testWidgets('déconnexion : plus aucune page derrière la connexion',
        (tester) async {
      final (api, navigator) = await logoutOverAnotherPage(tester);
      expect(api.calls, ['logout']);
      expect(find.text('page login'), findsOneWidget);
      expect(navigator.canPop(), isFalse);
      expect(find.text('page dessous', skipOffstage: false), findsNothing);
      expect(currentTab.value, AppTab.home.index);
    });

    testWidgets('déconnexion lente touchée deux fois : la saisie reste',
        (tester) async {
      final hold = Completer<void>();
      final (api, _) = await logoutOverAnotherPage(tester, hold: hold);
      // Plus de session à fermer : le second appui n'attend pas.
      api.holdLogout = null;
      await tester.tap(find.text('Déconnexion'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'ana@b.fr');

      hold.complete();
      await tester.pumpAndSettle();
      expect(api.calls, ['logout', 'logout']);
      expect(find.text('ana@b.fr'), findsOneWidget);
    });

    testWidgets(
        'profil quitté pendant la déconnexion : onglet Accueil, sans '
        'ouvrir la connexion', (tester) async {
      final hold = Completer<void>();
      final (_, navigator) = await logoutOverAnotherPage(tester, hold: hold);
      navigator.pop();
      await tester.pumpAndSettle();
      hold.complete();
      await tester.pumpAndSettle();
      expect(find.text('page dessous'), findsOneWidget);
      expect(currentTab.value, AppTab.home.index);
    });
  });

  group('modification du profil', () {
    test('codes affichés avec leurs libellés', () async {
      final api = _FakeApi(user: User(email: 'ana@b.fr'))
        ..prefs = const UserPreferences(
            diet: 'vegetarian', allergies: {'gluten', 'nuts'});
      final c = ProfileController(api: api);
      await c.load();

      expect(c.displayPreferences.map((p) => p.value),
          ['Végétarien', 'Gluten, Fruits à coque']);
      expect(c.profileTag, 'Végétarien');
      expect(c.currentEdit.diet, 'vegetarian');
      expect(c.currentEdit.allergies, {'gluten', 'nuts'});
      c.dispose();
    });

    test('ancien choix « Fruits de mer » : crustacés et mollusques', () async {
      final api = _FakeApi(user: User(email: 'ana@b.fr'))
        ..prefs = const UserPreferences(allergies: {'seafood', 'soy'});
      final c = ProfileController(api: api);
      await c.load();

      expect(c.displayPreferences.map((p) => p.value),
          ['Crustacés, Mollusques, Soja']);
      expect(c.currentEdit.allergies, {'crustaces', 'mollusques', 'soy'});
      c.dispose();
    });

    test('enregistrer : nom seulement s il change, puis préférences', () async {
      final api = _FakeApi(user: User(email: 'ana@b.fr', firstName: 'Ana'));
      final c = ProfileController(api: api);
      await c.load();

      final ok = await c.saveProfile((
        firstName: 'Ana',
        lastName: '',
        diet: 'vegan',
        allergies: {'soy'},
        preferencesKnown: true,
      ), initial: c.currentEdit);
      expect(ok, isTrue);
      expect(api.calls, ['prefs vegan soy']);
      expect(c.displayPreferences.map((p) => p.value), ['Végan', 'Soja']);

      await c.saveProfile((
        firstName: 'Anna',
        lastName: 'Lopez',
        diet: null,
        allergies: <String>{},
        preferencesKnown: true,
      ), initial: c.currentEdit);
      expect(api.calls.last, 'prefs null ');
      expect(api.calls, contains('name Anna Lopez'));
      expect(c.displayName, 'Anna Lopez');
      expect(c.displayPreferences, isEmpty);
      c.dispose();
    });

    /// [from] avec un autre prénom, comme la boîte le renvoie.
    ProfileEdit renamed(ProfileEdit from) => (
          firstName: 'Anna',
          lastName: from.lastName,
          diet: from.diet,
          allergies: from.allergies,
          preferencesKnown: from.preferencesKnown,
        );

    test('prénom seul : régime et allergies ne sont pas renvoyés', () async {
      final api = _FakeApi(user: User(email: 'ana@b.fr', firstName: 'Ana'))
        ..prefs =
            const UserPreferences(diet: 'vegetarian', allergies: {'gluten'});
      final c = ProfileController(api: api);
      await c.load();

      final initial = c.currentEdit;
      expect(await c.saveProfile(renamed(initial), initial: initial), isTrue);
      expect(api.calls, ['name Anna ']);
      c.dispose();
    });

    test('préférences illisibles : signalées, jamais enregistrées', () async {
      final api = _FakeApi(user: User(email: 'ana@b.fr', firstName: 'Ana'))
        ..failPrefs = true;
      final c = ProfileController(api: api);
      await c.load();
      expect(c.preferencesUnavailable, isTrue);
      expect(c.folders, hasLength(2), reason: 'le reste du profil s\'affiche');
      expect(c.favoriteCount, 5);

      final initial = c.currentEdit;
      expect(initial.preferencesKnown, isFalse);
      expect(await c.saveProfile(renamed(initial), initial: initial), isTrue);
      expect(api.calls, ['name Anna ']);

      api.failPrefs = false;
      await c.load();
      expect(c.preferencesUnavailable, isFalse);
      expect(c.currentEdit.preferencesKnown, isTrue);
      c.dispose();
    });

    test('boîte ouverte avant la fin du chargement : rien n\'est effacé',
        () async {
      final api = _FakeApi(user: User(email: 'ana@b.fr', firstName: 'Ana'))
        ..prefs = const UserPreferences(allergies: {'gluten'});
      final c = ProfileController(api: api);
      final initial = c.currentEdit;
      expect(initial.preferencesKnown, isFalse);
      await c.load();

      expect(await c.saveProfile(renamed(initial), initial: initial), isTrue);
      expect(api.calls, ['name Anna ']);
      expect(api.prefs.allergies, {'gluten'});
      c.dispose();
    });

    test('préférences changées ailleurs pendant la saisie : pas écrasées',
        () async {
      final api = _FakeApi(user: User(email: 'ana@b.fr', firstName: 'Ana'))
        ..prefs = const UserPreferences(allergies: {'gluten'});
      final c = ProfileController(api: api);
      await c.load();
      final initial = c.currentEdit;
      api.prefs = const UserPreferences(allergies: {'gluten', 'nuts'});
      await c.load();

      await c.saveProfile(renamed(initial), initial: initial);
      expect(api.prefs.allergies, {'gluten', 'nuts'});
      c.dispose();
    });

    test('régime seul changé : les allergies sont signalées inchangées',
        () async {
      final api = _FakeApi(user: User(email: 'ana@b.fr'))
        ..prefs = const UserPreferences(allergies: {'gluten'});
      final c = ProfileController(api: api);
      await c.load();
      final initial = c.currentEdit;
      ProfileEdit edit(String? diet, Set<String> allergies) => (
            firstName: initial.firstName,
            lastName: initial.lastName,
            diet: diet,
            allergies: allergies,
            preferencesKnown: true,
          );

      await c.saveProfile(edit('vegan', {'gluten'}), initial: initial);
      await c.saveProfile(edit(null, {'soy'}), initial: initial);
      expect(api.calls, [
        'prefs vegan gluten (allergies inchangées)',
        'prefs null soy (régime inchangé)',
      ]);
      c.dispose();
    });

    test('nom changé ailleurs pendant la saisie : pas remis à l\'ancien',
        () async {
      final api = _FakeApi(user: User(email: 'ana@b.fr', firstName: 'Ana'));
      final c = ProfileController(api: api);
      await c.load();
      final initial = c.currentEdit;
      api.user = User(email: 'ana@b.fr', firstName: 'Zoé');
      expect(await c.saveProfile(initial, initial: initial), isTrue);
      expect(api.calls, isEmpty);
      c.dispose();
    });

    test('personne de connecté : rien n\'est annoncé comme enregistré',
        () async {
      final c = ProfileController(api: _FakeApi());
      await c.load();
      final initial = c.currentEdit;
      expect(await c.saveProfile(initial, initial: initial), isFalse);
      c.dispose();
    });

    for (final (device, size) in [
      ('ordinateur', const Size(1400, 900)),
      ('téléphone', const Size(400, 900)),
    ]) {
      testWidgets('préférences illisibles sur $device : le profil le dit',
          (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final api = _FakeApi(user: User(email: 'ana@b.fr', firstName: 'Ana'))
          ..failPrefs = true;
        await tester.pumpWidget(MaterialApp(
          home: ProfilePage(controller: ProfileController(api: api)),
        ));
        await tester.pumpAndSettle();

        // Dans « Mes préférences » ; sur ordinateur, aussi en haut.
        expect(find.text('Préférences indisponibles pour le moment'),
            findsNWidgets(size.width < 768 ? 1 : 2));
        expect(find.text('Aucune préférence'), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('préférences illisibles : la boîte ne propose que le nom',
        (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final api = _FakeApi(user: User(email: 'ana@b.fr', firstName: 'Ana'))
        ..failPrefs = true;
      await tester.pumpWidget(MaterialApp(
        home: ProfilePage(controller: ProfileController(api: api)),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Modifier mes infos'));
      await tester.pumpAndSettle();

      expect(
          find.text(
              'Régime et allergies non chargés : ils ne seront pas modifiés.'),
          findsOneWidget);
      expect(find.text('Gluten'), findsNothing);
      expect(find.text('Pescétarien'), findsNothing);

      await tester.enterText(find.byType(TextField).first, 'Anna');
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();
      expect(api.calls, ['name Anna ']);
      expect(find.text('Profil enregistré.'), findsOneWidget);
    });

    testWidgets('« Modifier mes infos » ouvre la boîte et enregistre les choix',
        (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final api = _FakeApi(user: User(email: 'ana@b.fr', firstName: 'Ana'));
      await tester.pumpWidget(MaterialApp(
        home: ProfilePage(controller: ProfileController(api: api)),
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Modifier mes infos'));
      await tester.pumpAndSettle();
      expect(find.text('Mes informations'), findsOneWidget);

      await tester.tap(find.text('Pescétarien'));
      await tester.tap(find.text('Gluten'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();

      expect(api.calls, ['prefs pescatarian gluten']);
      expect(find.text('Pescétarien'), findsWidgets);
      expect(find.text('Profil enregistré.'), findsOneWidget);
    });

    testWidgets('une ligne de préférence ouvre aussi la boîte', (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final api = _FakeApi(user: User(email: 'ana@b.fr'));
      await tester.pumpWidget(MaterialApp(
        home: ProfilePage(controller: ProfileController(api: api)),
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Régime'));
      await tester.pumpAndSettle();
      expect(find.text('Mes informations'), findsOneWidget);
      expect(find.text('Prénom'), findsOneWidget);
      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();
      expect(api.calls, isEmpty);
    });
  });
}
