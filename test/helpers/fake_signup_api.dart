import 'package:eco_diet_v0/models/recipe.dart';
import 'package:eco_diet_v0/models/taste_profile.dart';
import 'package:eco_diet_v0/models/user.dart' as models;
import 'package:eco_diet_v0/services/ecodiet_api.dart';

/// Ce que l'inscription envoie.
typedef Signup = ({
  String email,
  String password,
  String? lastName,
  String? firstName,
  String? pseudo,
  Map<String, dynamic>? profile,
});

/// Fausse API : seules les méthodes utilisées par l'inscription sont simulées.
class FakeSignupApi implements EcoDietApi {
  FakeSignupApi({required this.previews});

  /// Réponses du serveur, modifiables par chaque test.
  Future<List<RecipePreview>> Function() previews;
  Future<bool> Function(String pseudo) pseudoFree = (_) async => true;
  Future<ApiResult<models.User>> Function() signupAnswer = () async =>
      ApiResult.success(models.User(userId: 'u1', email: 'ana@exemple.fr'));

  @override
  bool lastSignupNeedsEmailConfirmation = false;

  final checkedPseudos = <String>[];
  final signups = <Signup>[];
  final savedTastes = <({
    TasteProfile profile,
    String? email,
    String? userId,
    String source
  })>[];
  int catalogReads = 0;

  @override
  bool get isLoggedIn => false;

  @override
  Future<bool> isPseudoAvailable(String pseudo) {
    checkedPseudos.add(pseudo);
    return pseudoFree(pseudo);
  }

  @override
  Future<List<RecipePreview>> getAllRecipePreviews() {
    catalogReads++;
    return previews();
  }

  @override
  Future<ApiResult<models.User>> register({
    required String email,
    required String password,
    String? lastName,
    String? firstName,
    String? pseudo,
    Map<String, dynamic>? profile,
  }) {
    signups.add((
      email: email,
      password: password,
      lastName: lastName,
      firstName: firstName,
      pseudo: pseudo,
      profile: profile,
    ));
    return signupAnswer();
  }

  @override
  Future<TasteProfile> saveTasteProfile(TasteProfile profile,
      {String? email, String? userId, String source = 'swipe'}) async {
    savedTastes
        .add((profile: profile, email: email, userId: userId, source: source));
    return profile;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}
