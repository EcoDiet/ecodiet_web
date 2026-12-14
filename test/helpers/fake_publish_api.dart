import 'package:eco_diet_v0/models/public_profile.dart';
import 'package:eco_diet_v0/models/recipe.dart';
import 'package:eco_diet_v0/services/ecodiet_api.dart';
import 'package:eco_diet_v0/services/recipe_publisher.dart';
import 'package:eco_diet_v0/services/social_service.dart';

/// Fausse API : seules les méthodes utilisées par le formulaire de publication
/// sont simulées. Chaque test apporte son faux envoi ([recipePublisher]).
class FakePublishApi implements EcoDietApi {
  FakePublishApi({this.recipePublisher, this.profile, this.previews});

  @override
  final RecipePublisher? recipePublisher;

  /// Réponse du profil public ; sans elle, pas de compte Supabase.
  final Future<PublicProfile?> Function()? profile;

  /// Réponse du catalogue ; vide sinon.
  final Future<List<RecipePreview>> Function()? previews;

  int cacheInvalidations = 0;

  @override
  SocialService? get social => profile == null ? null : _FakeSocial(profile!);

  @override
  Future<List<RecipePreview>> getAllRecipePreviews() async =>
      await previews?.call() ?? [];

  @override
  void invalidateCatalogCache() => cacheInvalidations++;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

class _FakeSocial implements SocialService {
  _FakeSocial(this.profile);

  final Future<PublicProfile?> Function() profile;

  @override
  Future<PublicProfile?> myProfile() => profile();

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}
