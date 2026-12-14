import 'package:cached_network_image/cached_network_image.dart';
import 'package:eco_diet_v0/models/recipe_display.dart';
import 'package:eco_diet_v0/pages/feed/feed_widgets.dart';
import 'package:eco_diet_v0/pages/folder/folder_widgets.dart';
import 'package:eco_diet_v0/pages/recipe_infos/recipe_infos_widgets.dart';
import 'package:eco_diet_v0/pages/taste/swipe_card.dart';
import 'package:eco_diet_v0/pages/taste/swipe_recipe_details.dart';
import 'package:eco_diet_v0/utils/app_colors.dart';
import 'package:eco_diet_v0/utils/app_style.dart';
import 'package:eco_diet_v0/widgets/cover_network_image.dart';
import 'package:eco_diet_v0/widgets/recipe/recipe_card.dart';
import 'package:eco_diet_v0/widgets/recipe/recipe_photo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

// La photo d'une recette, et la feuille qui la remplace quand elle manque ou
// ne se charge pas : la même partout, à la taille près.

void main() {
  Future<void> show(WidgetTester tester, Widget child, Size size) =>
      tester.pumpWidget(MaterialApp(
        // La police de l'app : celle des tests, très large, déborde.
        theme: ThemeData(textTheme: GoogleFonts.interTextTheme()),
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox.fromSize(size: size, child: child),
          ),
        ),
      ));

  RecipeDisplayModel recipe(String? imageUrl) => RecipeDisplayModel(
        id: 'r1',
        title: 'Curry',
        category: 'plat principal',
        ingredients: const ['Lentilles'],
        durationMinutes: 30,
        imageUrl: imageUrl,
      );

  final leaf = find.descendant(
      of: find.byType(RecipePhoto), matching: find.byType(Icon));

  void expectLeaf(WidgetTester tester, double size) {
    final icon = tester.widget<Icon>(leaf);
    expect(icon.icon, Icons.eco);
    expect(icon.size, size);
    expect(icon.color, Colors.white.withValues(alpha: 0.6));
    final background = tester
        .widget<DecoratedBox>(find.descendant(
            of: find.byType(RecipePhoto), matching: find.byType(DecoratedBox)))
        .decoration as BoxDecoration;
    expect((background.gradient! as LinearGradient).colors,
        [AppColors.green, AppColors.lightGreen]);
  }

  for (final missing in [null, '']) {
    testWidgets('sans photo (${missing ?? 'null'}) : la feuille',
        (tester) async {
      await show(tester, RecipePhoto(imageUrl: missing, leafSize: 48),
          const Size(200, 100));
      expectLeaf(tester, 48);
      expect(find.byType(CoverNetworkImage), findsNothing);
    });
  }

  testWidgets('avec photo : elle couvre la feuille, qui reste dessous',
      (tester) async {
    await show(
        tester,
        const RecipePhoto(imageUrl: 'https://x.test/a.jpg', leafSize: 48),
        const Size(200, 100));
    expectLeaf(tester, 48);
    expect(
        tester
            .widget<CoverNetworkImage>(find.byType(CoverNetworkImage))
            .imageUrl,
        'https://x.test/a.jpg');
    expect(tester.getRect(find.byType(CoverNetworkImage)),
        const Rect.fromLTWH(0, 0, 200, 100));
  });

  testWidgets('photo en attente ou en échec : rien ne cache la feuille',
      (tester) async {
    await show(
        tester,
        const RecipePhoto(imageUrl: 'https://x.test/a.jpg', leafSize: 48),
        const Size(200, 100));
    final photo = find.byType(CachedNetworkImage);
    final context = tester.element(photo);
    final widget = tester.widget<CachedNetworkImage>(photo);
    for (final shown in [
      widget.placeholder!(context, widget.imageUrl),
      widget.errorWidget!(context, widget.imageUrl, 'panne'),
    ]) {
      expect(shown, isA<SizedBox>().having((box) => box.child, 'child', null));
    }
  });

  // Place de la photo dans chaque carte, et taille de sa feuille.
  for (final (name, size, leafSize, photo, build) in <(
    String,
    Size,
    double,
    Rect,
    Widget Function(RecipeDisplayModel),
  )>[
    (
      'dossier sur ordinateur',
      const Size(558, 159),
      32,
      const Rect.fromLTWH(0, 0, 104, 159),
      (r) => FolderRecipeCard(recipe: r, onRemove: () {}),
    ),
    (
      'dossier sur téléphone',
      const Size(360, 90),
      32,
      const Rect.fromLTWH(0, 0, 104, 90),
      (r) => FolderRecipeCard(recipe: r),
    ),
    (
      'fil',
      const Size(400, 600),
      56,
      const Rect.fromLTWH(0, 60, 400, 300),
      (r) => FeedPost(recipe: r, onToggleFavorite: () {}),
    ),
  ]) {
    for (final url in [null, 'https://x.test/a.jpg']) {
      testWidgets('$name, ${url == null ? 'sans' : 'avec'} photo',
          (tester) async {
        await show(tester, build(recipe(url)), size);
        expect(tester.getRect(find.byType(RecipePhoto)), photo);
        expectLeaf(tester, leafSize);
        expect(find.byType(CoverNetworkImage),
            url == null ? findsNothing : findsOneWidget);
      });
    }
  }

  testWidgets('dossier : la carte arrondit les coins de la photo',
      (tester) async {
    await show(tester, FolderRecipeCard(recipe: recipe('https://x.test/a.jpg')),
        const Size(360, 90));
    final card = tester.widget<Material>(find
        .ancestor(of: find.byType(RecipePhoto), matching: find.byType(Material))
        .first);
    expect((card.borderRadius, card.clipBehavior),
        (AppRadius.card, Clip.antiAlias));
  });

  for (final (name, leafSize, child) in <(String, double, Widget)>[
    ('carte de recette', 40, RecipeCard(recipe: recipe(null))),
    ('carte à swiper', 64, SwipeRecipeCard(recipe: recipe(null))),
    (
      'détail d une carte à swiper',
      52,
      SwipeRecipeDetails(
        recipe: recipe(null),
        onCollapse: () {},
        loadSteps: (_) async => const [],
      ),
    ),
    (
      'fiche recette sur téléphone',
      72,
      CustomScrollView(slivers: [
        RecipePhotoBar(
          title: 'Curry',
          photo: '',
          isFavorite: false,
          onBack: () {},
          onToggleFavorite: () {},
        ),
      ]),
    ),
  ]) {
    testWidgets('$name : la même feuille', (tester) async {
      await show(tester, child, const Size(340, 520));
      expectLeaf(tester, leafSize);
    });
  }
}
