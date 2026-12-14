import 'package:eco_diet_v0/utils/app_colors.dart';
import 'package:eco_diet_v0/utils/app_style.dart';
import 'package:eco_diet_v0/widgets/app_button.dart';
import 'package:eco_diet_v0/widgets/app_card.dart';
import 'package:eco_diet_v0/widgets/app_dialog.dart';
import 'package:eco_diet_v0/widgets/app_empty_state.dart';
import 'package:eco_diet_v0/widgets/app_error_box.dart';
import 'package:eco_diet_v0/widgets/app_list_card.dart';
import 'package:eco_diet_v0/widgets/app_menu_button.dart';
import 'package:eco_diet_v0/widgets/app_message.dart';
import 'package:eco_diet_v0/widgets/app_message_field.dart';
import 'package:eco_diet_v0/widgets/app_pill.dart';
import 'package:eco_diet_v0/widgets/app_search_field.dart';
import 'package:eco_diet_v0/widgets/app_sheet.dart';
import 'package:eco_diet_v0/widgets/app_text_field.dart';
import 'package:eco_diet_v0/widgets/card_carousel.dart';
import 'package:eco_diet_v0/widgets/removable_chip.dart';
import 'package:eco_diet_v0/widgets/section_title.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/screen.dart';

// Pièces communes du style « Doux » : ce que toutes les pages attendent
// d'elles (action, zone à toucher, lecteurs d'écran, textes longs).

Future<void> _pump(WidgetTester tester, Widget child,
    {double width = 400, double textScale = 1}) async {
  setScreenSize(tester, Size(width, 800));
  await tester.pumpWidget(MaterialApp(
    // Ordinateur : là où Material rétrécit ses boutons.
    theme: ThemeData(visualDensity: VisualDensity.compact),
    builder: (context, page) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: page!,
    ),
    home: Scaffold(body: Align(alignment: Alignment.topLeft, child: child)),
  ));
  await tester.pumpAndSettle();
}

void main() {
  group('AppButton', () {
    final buttons = <String, AppButton Function(VoidCallback?)>{
      'principal': (f) =>
          AppButton.primary(label: 'Aller', icon: Icons.add, onPressed: f),
      'secondaire': (f) => AppButton.secondary(label: 'Aller', onPressed: f),
      'discret': (f) => AppButton.quiet(label: 'Aller', onPressed: f),
      'dangereux': (f) => AppButton.danger(label: 'Aller', onPressed: f),
      'sur fond foncé': (f) => AppButton.onDark(label: 'Aller', onPressed: f),
    };
    for (final MapEntry(key: name, value: build) in buttons.entries) {
      testWidgets('$name : 44 px au moins, rond, une action', (tester) async {
        var taps = 0;
        await _pump(tester, build(() => taps++));
        expect(tester.getSize(find.byType(AppButton)).height,
            greaterThanOrEqualTo(AppSizes.touchTarget));
        final style = tester
            .widget<ButtonStyleButton>(find.bySubtype<ButtonStyleButton>())
            .style!;
        expect(style.shape!.resolve({}), isA<StadiumBorder>());
        await tester.tap(find.text('Aller'));
        expect(taps, 1);
        final semantics = tester.getSemantics(find.text('Aller'));
        expect(semantics, isSemantics(isButton: true, label: 'Aller'));
      });

      testWidgets('$name : inactif sans action', (tester) async {
        await _pump(tester, build(null));
        expect(
            tester.getSemantics(find.text('Aller')),
            isSemantics(
                isButton: true, isEnabled: false, hasEnabledState: true));
      });
    }

    testWidgets('texte long et agrandi : passe à la ligne', (tester) async {
      await _pump(
          tester,
          AppButton.primary(
              label: 'Enregistrer toutes les modifications du dossier',
              icon: Icons.add,
              onPressed: () {}),
          width: 240,
          textScale: 2);
      expect(tester.takeException(), isNull);
      expect(
          tester.getSize(find.byType(AppButton)).width, lessThanOrEqualTo(240));
    });
  });

  group('AppIconButton', () {
    testWidgets('44 px, nommé pour les lecteurs d écran', (tester) async {
      var taps = 0;
      await _pump(
          tester,
          AppIconButton.primary(
              icon: Icons.add,
              tooltip: 'Créer un dossier',
              onPressed: () => taps++));
      expect(tester.getSize(find.byType(IconButton)), const Size.square(44));
      await tester.tap(find.byTooltip('Créer un dossier'));
      expect(taps, 1);
      expect(tester.getSemantics(find.byType(IconButton)),
          isSemantics(isButton: true, tooltip: 'Créer un dossier'));
    });

    testWidgets('occupé : plus rien à toucher', (tester) async {
      var taps = 0;
      setScreenSize(tester, const Size(400, 800));
      await tester.pumpWidget(MaterialApp(
        home: AppIconButton(
            icon: Icons.delete_outline,
            tooltip: 'Supprimer',
            busy: true,
            onPressed: () => taps++),
      ));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byIcon(Icons.delete_outline), findsNothing);
      await tester.tap(find.byTooltip('Supprimer'), warnIfMissed: false);
      expect(taps, 0);
    });
  });

  testWidgets('AppCard : cliquable seulement avec une action', (tester) async {
    await _pump(tester, const AppCard(child: Text('fixe')));
    expect(find.byType(InkWell), findsNothing);

    var taps = 0;
    await _pump(
        tester, AppCard(onTap: () => taps++, child: const Text('ouvrir')));
    await tester.tap(find.text('ouvrir'));
    expect(taps, 1);
  });

  testWidgets('AppListCard : une ligne est un seul bouton, lue en entier',
      (tester) async {
    final opened = <String>[];
    await _pump(
        tester,
        AppListCard(children: [
          AppListRow(
              icon: Icons.restaurant,
              title: 'Régime',
              subtitle: 'Végétarien',
              onTap: () => opened.add('régime')),
          AppListRow(
              icon: Icons.logout,
              title: 'Déconnexion',
              danger: true,
              onTap: () => opened.add('déconnexion')),
        ]));
    expect(find.byType(Divider), findsOneWidget, reason: 'entre deux lignes');
    expect(
        tester.getSemantics(find.text('Régime')),
        isSemantics(
            isButton: true, hasTapAction: true, label: 'Régime\nVégétarien'));
    for (final row in tester.widgetList(find.byType(AppListRow))) {
      expect(tester.getSize(find.byWidget(row)).height,
          greaterThanOrEqualTo(AppSizes.touchTarget));
    }
    await tester.tap(find.text('Végétarien'));
    await tester.tap(find.text('Déconnexion'));
    expect(opened, ['régime', 'déconnexion']);
  });

  testWidgets('SectionTitle : un titre, même hauteur avec ou sans action',
      (tester) async {
    await _pump(tester, const SectionTitle('Mes préférences'));
    expect(tester.getSemantics(find.text('Mes préférences')),
        isSemantics(isHeader: true));
    final alone = tester.getSize(find.byType(SectionTitle)).height;

    await _pump(
        tester,
        SectionTitle('Mes dossiers',
            action: AppButton.primary(label: 'Nouveau', onPressed: () {})));
    expect(tester.getSize(find.byType(SectionTitle)).height, alone);
  });

  testWidgets('SectionTitle : le nombre à côté du titre, pas au bout',
      (tester) async {
    await _pump(tester, const SectionTitle('Étapes', count: 12));
    final title = tester.getRect(find.text('Étapes'));
    expect(tester.getRect(find.byType(AppPill)).left,
        closeTo(title.right + AppSpacing.s, 1));

    await _pump(
        tester, const SectionTitle('Un titre vraiment très long', count: 12),
        width: 160, textScale: 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AppPill : sans icône, le texte seul', (tester) async {
    await _pump(tester, const AppPill(label: 'Dessert'));
    expect(find.byType(Icon), findsNothing);
    expect(find.text('Dessert'), findsOneWidget);
  });

  testWidgets('AppMenuButton : choisir une action, pas une inactive',
      (tester) async {
    final chosen = <int>[];
    await _pump(
        tester,
        AppMenuButton<int>(
          tooltip: 'Options',
          onSelected: chosen.add,
          items: const [
            AppMenuItem(value: 1, icon: Icons.edit, label: 'Modifier'),
            AppMenuItem(
                value: 2, icon: Icons.flag, label: 'Signalé', enabled: false),
          ],
        ));
    await tester.tap(find.byTooltip('Options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Signalé'));
    await tester.pumpAndSettle();
    expect(chosen, isEmpty);
    await tester.tap(find.text('Modifier'));
    await tester.pumpAndSettle();
    expect(chosen, [1]);
    expect(find.text('Modifier'), findsNothing);
  });

  testWidgets('showAppSheet : défile, et rend ce qu on y choisit',
      (tester) async {
    String? choice;
    await _pump(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () async => choice = await showAppSheet<String>(
              context,
              title: 'Choisir',
              builder: (context) => Column(children: [
                for (var i = 0; i < 40; i++)
                  TextButton(
                      onPressed: () => Navigator.pop(context, '$i'),
                      child: Text('Choix $i')),
              ]),
            ),
            child: const Text('ouvrir'),
          ),
        ));
    await tester.tap(find.text('ouvrir'));
    await tester.pumpAndSettle();
    expect(find.text('Choisir'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Choix 39'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choix 39'));
    await tester.pumpAndSettle();
    expect(choice, '39');
    expect(find.text('Choisir'), findsNothing);
  });

  testWidgets('AppMessageField : le bouton attend un texte, puis l envoi',
      (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    var sent = 0;
    Widget field({bool busy = false}) => AppMessageField(
        controller: controller,
        hint: 'Ton avis',
        sendTooltip: 'Publier',
        maxLength: 50,
        busy: busy,
        onSend: () => sent++);
    await _pump(tester, field());
    await tester.tap(find.byTooltip('Publier'));
    final icon = find.byIcon(Icons.send_rounded);
    expect(IconTheme.of(tester.element(icon)).color,
        AppColors.green.withValues(alpha: 0.38),
        reason: 'inactif : pâle, pas noir');
    await tester.enterText(find.byType(TextField), '   ');
    await tester.pump();
    await tester.tap(find.byTooltip('Publier'));
    expect(sent, 0, reason: 'rien à envoyer');

    await tester.enterText(find.byType(TextField), 'Très bon');
    await tester.pump();
    await tester.tap(find.byTooltip('Publier'));
    expect(sent, 1);
    expect(controller.text, 'Très bon', reason: 'gardé tant que non envoyé');

    await tester
        .pumpWidget(MaterialApp(home: Scaffold(body: field(busy: true))));
    await tester.tap(find.byTooltip('Publier'));
    expect(sent, 1, reason: 'envoi en cours');
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('AppPill : un texte long passe à la ligne', (tester) async {
    await _pump(
        tester,
        const AppPill(
            icon: Icons.eco, label: 'Préférences indisponibles pour le moment'),
        width: 180);
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(AppPill)).height, greaterThan(40));
  });

  testWidgets('AppEmptyState : titre, puis quoi faire', (tester) async {
    await _pump(
        tester,
        const AppEmptyState(
            icon: Icons.folder,
            title: 'Aucun dossier',
            message: 'Crée-en un.'));
    expect(tester.getTopLeft(find.text('Crée-en un.')).dy,
        greaterThan(tester.getTopLeft(find.text('Aucun dossier')).dy));
    expect(tester.getSize(find.byType(AppCard)).width, 400);
  });

  testWidgets('AppEmptyState : une autre action que « Réessayer »',
      (tester) async {
    var opened = 0;
    await _pump(
        tester,
        AppEmptyState(
            icon: Icons.person_outline,
            title: 'Connecte-toi',
            action: AppButton.primary(
                label: 'Se connecter', onPressed: () => opened++)));
    await tester.tap(find.text('Se connecter'));
    expect(opened, 1);
    expect(find.text('Réessayer'), findsNothing);
  });

  testWidgets('AppEmptyState : « Réessayer » si on peut recommencer',
      (tester) async {
    var retries = 0;
    await _pump(
        tester,
        AppEmptyState(
            icon: Icons.cloud_off,
            title: 'Illisible',
            onRetry: () => retries++));
    await tester.tap(find.text('Réessayer'));
    expect(retries, 1);

    await _pump(
        tester, const AppEmptyState(icon: Icons.cloud_off, title: 'Illisible'));
    expect(find.text('Réessayer'), findsNothing);
  });

  testWidgets('AppEmptyState : sa propre hauteur, même seule sur la page',
      (tester) async {
    await _pump(
        tester,
        const Center(
            child: AppEmptyState(icon: Icons.cloud_off, title: 'Illisible')));
    expect(tester.getSize(find.byType(AppCard)).height, lessThan(200));
  });

  testWidgets('AppSearchField : écrire, puis effacer par la croix',
      (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final typed = <String>[];
    Widget field({VoidCallback? onClear}) => AppSearchField(
        controller: controller,
        hint: 'Chercher',
        onChanged: typed.add,
        onClear: onClear);
    await _pump(tester, field());
    expect(find.byTooltip('Effacer'), findsNothing);
    await tester.enterText(find.byType(TextField), 'ail');
    expect(typed, ['ail']);

    await _pump(tester, field(onClear: controller.clear));
    await tester.tap(find.byTooltip('Effacer'));
    expect(controller.text, isEmpty);
  });

  testWidgets('champs : le cadre fait toute la hauteur, même sur ordinateur',
      (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    for (final field in [
      AppSearchField(controller: controller, hint: 'Aide'),
      AppTextField(controller: controller, label: 'Nom', hint: 'Aide'),
    ]) {
      await _pump(tester, field);
      // Cadre plus petit que le champ : le texte n'y serait plus centré.
      final box = tester.getRect(find.byType(TextField));
      expect(box.height, AppSizes.field);
      expect(tester.getCenter(find.text('Aide')).dy, closeTo(box.center.dy, 1));
    }
  });

  testWidgets('RemovableChip : dit ce qu elle retire, un seul bouton',
      (tester) async {
    final semantics = tester.ensureSemantics();
    var removed = 0;
    await _pump(
        tester,
        RemovableChip(
            label: 'Ail',
            semanticsLabel: 'Retirer Ail',
            onRemove: () => removed++));
    expect(tester.getSemantics(find.bySemanticsLabel('Retirer Ail')),
        isSemantics(label: 'Retirer Ail', isButton: true, hasTapAction: true));
    await tester.tap(find.text('Ail'));
    expect(removed, 1);
    semantics.dispose();
  });

  testWidgets('CardCarousel : défile jusqu à la dernière, construite au besoin',
      (tester) async {
    await _pump(
        tester,
        CardCarousel(
          height: 100,
          cardWidth: 200,
          sideMargin: 16,
          itemCount: 40,
          itemBuilder: (_, i) => Text('Carte $i'),
        ));
    expect(find.text('Carte 0'), findsOneWidget);
    expect(find.text('Carte 39'), findsNothing);
    final position =
        tester.state<ScrollableState>(find.byType(Scrollable)).position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(find.text('Carte 39'), findsOneWidget);
    expect(find.text('Carte 0'), findsNothing);
  });

  testWidgets('AppBackButton : texte sur ordinateur, flèche sur téléphone',
      (tester) async {
    var back = 0;
    await _pump(tester, AppBackButton(onPressed: () => back++), width: 1200);
    await tester.tap(find.text('Retour'));
    await _pump(tester, AppBackButton(onPressed: () => back++));
    expect(find.text('Retour'), findsNothing);
    await tester.tap(find.byTooltip('Retour'));
    expect(back, 2);
  });

  testWidgets('AppTextField : aide, erreur à sa place, limite et attente',
      (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    Widget field({String? error, bool busy = false}) => AppTextField(
        controller: controller,
        label: 'Pseudo',
        prefix: '@',
        helper: 'Visible par tous',
        error: error,
        busy: busy,
        maxLength: 5);
    await _pump(tester, field());
    expect(find.text('Visible par tous'), findsOneWidget);
    // Visible même avant la saisie : sinon il laisserait un vide.
    expect(
        tester
            .widget<AnimatedOpacity>(find.ancestor(
                of: find.text('@'), matching: find.byType(AnimatedOpacity)))
            .opacity,
        1);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.enterText(find.byType(TextField), 'camille');
    expect(controller.text, 'camil');
    await tester.pump();
    expect(find.text('5/5'), findsOneWidget);

    // Sans attendre la fin : le rond tourne toujours.
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: field(error: 'Déjà pris', busy: true))));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Déjà pris'), findsOneWidget);
    expect(find.text('Visible par tous'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('AppTextField : saisie masquée, bouton et validation',
      (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final events = <String>[];
    await _pump(
        tester,
        AppTextField(
            controller: controller,
            label: 'Mot de passe',
            obscureText: true,
            trailing: AppButton.quiet(
                label: 'Afficher', onPressed: () => events.add('bouton')),
            onSubmitted: events.add));
    expect(
        tester.widget<TextField>(find.byType(TextField)).obscureText, isTrue);
    await tester.tap(find.text('Afficher'));
    await tester.enterText(find.byType(TextField), 'secret');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    expect(events, ['bouton', 'secret']);
  });

  testWidgets('AppErrorBox : annoncé, sans déborder', (tester) async {
    final handle = tester.ensureSemantics();
    const message = 'Connexion impossible : vérifie ton réseau et réessaie.';
    await _pump(tester, const AppErrorBox(message), width: 200, textScale: 2);
    expect(tester.takeException(), isNull);
    expect(tester.getSemantics(find.text(message)),
        isSemantics(isLiveRegion: true, label: message));
    handle.dispose();
  });

  testWidgets('AppTextField : libellé visible et lu avec le champ',
      (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await _pump(tester,
        AppTextField(controller: controller, label: 'Prénom', hint: 'Ana'));
    expect(find.text('Prénom'), findsOneWidget);
    expect(tester.getSize(find.byType(TextField)).height,
        greaterThanOrEqualTo(AppSizes.field));
    expect(find.bySemanticsLabel(RegExp('Prénom')), findsOneWidget,
        reason: 'une seule fois');
    expect(tester.getSemantics(find.byType(EditableText)),
        isSemantics(isTextField: true));
    expect(tester.getSemantics(find.byType(EditableText)).label,
        contains('Prénom'));
    await tester.enterText(find.byType(AppTextField), 'Zoé');
    expect(controller.text, 'Zoé');
  });

  testWidgets('AppDialog : petit écran et grand texte, tout reste accessible',
      (tester) async {
    await _pump(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (context) => AppDialog(
                title: 'Titre',
                content: Text('Une longue explication. ' * 60),
                actions: [
                  AppButton.quiet(
                      label: 'Annuler',
                      onPressed: () => Navigator.pop(context)),
                  AppButton.primary(label: 'Enregistrer', onPressed: () {}),
                ],
              ),
            ),
            child: const Text('ouvrir'),
          ),
        ),
        width: 320,
        textScale: 1.5);
    await tester.tap(find.text('ouvrir'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(find.text('Titre'), findsNothing);
  });

  for (final width in [360.0, 1280.0]) {
    testWidgets('message bref sur $width px : lisible, sans déborder',
        (tester) async {
      await _pump(
          tester,
          Builder(
            builder: (context) => TextButton(
              onPressed: () => showAppMessage(context, 'Profil enregistré.'),
              child: const Text('montrer'),
            ),
          ),
          width: width);
      await tester.tap(find.text('montrer'));
      await tester.pumpAndSettle();
      expect(find.text('Profil enregistré.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('showAppMessage : un bouton dans le message', (tester) async {
    var undone = 0;
    await _pump(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showAppMessage(context, 'Recette retirée.',
                actionLabel: 'Annuler', onAction: () => undone++),
            child: const Text('montrer'),
          ),
        ));
    await tester.tap(find.text('montrer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(undone, 1);
    expect(find.text('Recette retirée.'), findsNothing);

    // Sans réponse, le message part seul au bout de quelques secondes.
    await tester.tap(find.text('montrer'));
    await tester.pumpAndSettle();
    expect(find.text('Recette retirée.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Recette retirée.'), findsNothing);
    expect(undone, 1);
  });

  test('textes lisibles : contraste de 4,5 au moins', () {
    double contrast(Color a, Color b) {
      final l = [a.computeLuminance(), b.computeLuminance()]..sort();
      return (l[1] + 0.05) / (l[0] + 0.05);
    }

    for (final (text, background) in [
      (Colors.white, AppColors.green),
      (Colors.white, AppColors.error),
      (Colors.white, AppColors.text),
      (AppColors.paleGreen, AppColors.text),
      (AppColors.green, Colors.white),
      (AppColors.green, AppColors.beige),
      (AppColors.error, Colors.white),
      (AppColors.muted, Colors.white),
      (AppColors.muted, AppColors.beige),
      (AppColors.deepGreen, AppColors.greenTint),
      (AppColors.orangeText, AppColors.orangeTint),
      (AppColors.redText, AppColors.redTint),
      (AppColors.text, AppColors.sand),
    ]) {
      expect(contrast(text, background), greaterThanOrEqualTo(4.5),
          reason: '$text sur $background');
    }
  });
}
