import 'dart:async';

import 'package:eco_diet_v0/models/recipe.dart';
import 'package:eco_diet_v0/models/user.dart';
import 'package:eco_diet_v0/services/ecodiet_api.dart';
import 'package:eco_diet_v0/services/review_service.dart';
import 'package:flutter/material.dart' show Color, Colors;

/// Fausse API de la fiche recette : la recette, les favoris et les dossiers.
/// Les avis et l'objectif se testent avec `FakeAccount`.
class FakeRecipeApi implements EcoDietApi {
  FakeRecipeApi({this.recipe, this.isLoggedIn = true});

  /// Recette de la base, ou `null` si elle n'a pas pu être lue.
  RecipeDetails? recipe;

  @override
  bool isLoggedIn;

  @override
  User? get currentUser =>
      isLoggedIn ? User(userId: 'u', email: 'u@exemple.fr') : null;

  Set<String> favorites = {};
  final List<UserFolder> folders = [];

  /// Faux si le serveur refuse les envois.
  bool saves = true;

  /// Faux s'il refuse seulement l'ajout d'une recette à un dossier.
  bool addsToFolder = true;

  /// Envois retenus tant que ce `Completer` n'est pas terminé.
  Completer<void>? hold;

  /// Vrai si les dossiers sont illisibles.
  bool failFolders = false;

  /// Vrai si lire la recette lance une erreur.
  bool failRecipe = false;

  int reads = 0;
  final List<String> calls = [];

  void addFolder(int id, String label) => folders.add(
      UserFolder(folderId: id, userId: 'u', label: label, color: Colors.red));

  // Sans compte Supabase : ni objectif, ni avis.
  @override
  bool get canSetGoal => false;

  @override
  ReviewService? get reviews => null;

  @override
  Future<RecipeDetails?> getRecipeDetails(String recipeId) async {
    reads++;
    if (failRecipe) throw Exception('panne');
    return recipe;
  }

  @override
  Future<Set<String>> getFavoriteIds() async => {...favorites};

  @override
  Future<List<UserFolder>> getFolders() async {
    if (failFolders) throw Exception('panne');
    return isLoggedIn ? List.of(folders) : [];
  }

  @override
  Future<bool> toggleFavorite(String recipeId, {bool? favorite}) async {
    calls.add('${favorite == true ? 'fav' : 'unfav'} $recipeId');
    await hold?.future;
    return saves;
  }

  @override
  Future<ApiResult<UserFolder>> createFolder(
      {required String label, int colorValue = 0xFFF4A259}) async {
    calls.add('create $label ${colorValue.toRadixString(16)}');
    await hold?.future;
    if (!isLoggedIn) return ApiResult.error('Non connecté');
    if (!saves) return ApiResult.error('panne');
    final folder = UserFolder(
        folderId: folders.length + 1,
        userId: 'u',
        label: label,
        color: Color(colorValue));
    folders.add(folder);
    return ApiResult.success(folder);
  }

  @override
  Future<bool> addRecipeToFolder(int folderId, String recipeId) async {
    calls.add('add $recipeId to $folderId');
    await hold?.future;
    return saves && addsToFolder;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

/// Recette complète, telle que la base la donne : accents et codes bruts.
RecipeDetails fakeRecipe({
  String id = 'r1',
  String title = 'Nouilles sautées',
  String photo = '',
  int minutes = 75,
  List<String> allergens = const ['gluten', 'fruits_a_coque'],
  List<String> ingredients = const [
    '200 g de nouilles',
    '2 carottes',
    '1.5 cuillère d huile d\'olive',
  ],
  List<String> utensils = const ['wok', 'couteau'],
  String steps = "['Cuire les nouilles', 'Ajouter les légumes']",
  List<String> occasions = const ['noel'],
  String? diet = 'vegetarian',
  String? dishType = 'plat_principal',
  String? authorId,
  String? authorPseudo,
  int? portions,
}) =>
    RecipeDetails(
      recipe: Recipe(
          recipeId: id,
          title: title,
          photo: photo,
          steps: steps,
          durationMinutes: minutes,
          timeBinId: 1),
      allergens: [
        for (final (i, label) in allergens.indexed)
          Allergen(allergenId: i, label: label),
      ],
      ingredients: [
        for (final (i, name) in ingredients.indexed)
          Ingredient(ingredientId: i, name: name),
      ],
      utensils: [
        for (final (i, name) in utensils.indexed)
          Utensil(utensilId: i, name: name),
      ],
      occasions: [
        for (final (i, label) in occasions.indexed)
          Occasion(occasionId: i, label: label),
      ],
      diet: diet == null ? null : Diet(dietId: 1, label: diet),
      dishType:
          dishType == null ? null : DishType(dishTypeId: 1, label: dishType),
      authorId: authorId,
      authorPseudo: authorPseudo,
      portions: portions,
    );
