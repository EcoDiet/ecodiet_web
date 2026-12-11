import 'package:flutter/foundation.dart';

import '../../models/user.dart';
import '../../services/ecodiet_api.dart';
import '../create_account/onboarding_options.dart';
import '../home/home_controller.dart';
import '../../utils/app_log.dart';

/// Nom affiché : prénom et nom, sinon la partie locale de l'e-mail.
String profileDisplayName(User? user) {
  if (user == null) return 'Utilisateur';
  final fullName =
      '${(user.prenom ?? '').trim()} ${(user.nom ?? '').trim()}'.trim();
  if (fullName.isNotEmpty) return fullName;
  final email = user.email.trim();
  if (email.isNotEmpty) return email.split('@').first;
  return 'Utilisateur';
}

String profileDisplayEmail(User? user) {
  final email = (user?.email ?? '').trim();
  return email.isEmpty ? 'utilisateur@ecodiet.fr' : email;
}

String avatarLetter(String displayName) {
  final name = displayName.trim();
  return name.isEmpty ? 'U' : name.substring(0, 1).toUpperCase();
}

bool isFavoritesFolder(UserFolder folder) =>
    folder.label.toLowerCase() == 'favoris';

/// « 1 recette », « 2 recettes ».
String countLabel(int count, String noun) =>
    '$count $noun${count > 1 ? 's' : ''}';

/// Libellé d'un code de régime des options d'inscription (`vegetarian` →
/// « Végétarien ») ; le texte brut sinon.
String dietCodeLabel(String code) {
  for (final o in dietOptions) {
    if (o.value == code) return o.label;
  }
  return code;
}

/// Libellés des allergies d'un profil (`gluten`, `nuts` → « Gluten, Fruits à
/// coque ») ; le texte brut d'un code inconnu.
String allergyCodesLabel(Iterable<String> codes) => [
      for (final code in allergyCodes(codes))
        allergyOptions
                .where((o) => o.value == code)
                .map((o) => o.label)
                .firstOrNull ??
            code,
    ].join(', ');

/// Ligne affichée dans « Mes préférences ».
typedef PreferenceRow = ({String label, String value});

/// Saisie de la boîte « Modifier le profil ».
typedef ProfileEdit = ({
  String prenom,
  String nom,
  String? regime,
  Set<String> allergies,
});

/// État et actions de la page profil. L'API est injectable pour les tests.
class ProfileController extends ChangeNotifier {
  ProfileController({EcoDietApi? api}) : _api = api ?? EcoDietApi();

  final EcoDietApi _api;
  bool _disposed = false;

  List<UserFolder> _folders = [];
  UserPreferences _preferences = const UserPreferences();
  int _favoriteCount = 0;
  bool _hasTasteProfile = false;

  List<UserFolder> get folders => _folders;
  int get favoriteCount => _favoriteCount;

  /// L'utilisateur a déjà fait le swipe de goûts.
  bool get hasTasteProfile => _hasTasteProfile;

  String get displayName => profileDisplayName(_api.currentUser);
  String get displayEmail => profileDisplayEmail(_api.currentUser);
  String get avatar => avatarLetter(displayName);
  String get profileTag {
    final rows = displayPreferences;
    return rows.isEmpty ? 'Aucune préférence' : rows.first.value;
  }

  /// Préférences avec des libellés lisibles (« Végétarien », « Gluten »).
  List<PreferenceRow> get displayPreferences => [
        if (_preferences.regime case final regime?)
          (label: 'Régime', value: dietCodeLabel(regime)),
        if (_preferences.allergies.isNotEmpty)
          (
            label: 'Allergènes',
            value: allergyCodesLabel(_preferences.allergies)
          ),
      ];

  /// Valeurs actuelles, pour pré-remplir la boîte de modification.
  ProfileEdit get currentEdit {
    final user = _api.currentUser;
    return (
      prenom: (user?.prenom ?? '').trim(),
      nom: (user?.nom ?? '').trim(),
      regime: _preferences.regime,
      allergies: allergyCodes(_preferences.allergies),
    );
  }

  /// Enregistre nom, régime et allergies, puis recharge le profil. Les
  /// recommandations de l'accueil sont recalculées au prochain affichage.
  Future<bool> saveProfile(ProfileEdit edit) async {
    final before = currentEdit;
    if (edit.prenom != before.prenom || edit.nom != before.nom) {
      final result =
          await _api.updateProfile(prenom: edit.prenom, nom: edit.nom);
      if (!result.isSuccess) return false;
    }
    final saved = await _api.saveUserPreferences(
      regime: edit.regime,
      allergies: edit.allergies,
    );
    HomeController.invalidateCache();
    await load();
    return saved;
  }

  /// Le dossier « Favoris » affiche le nombre de favoris, pas son compteur.
  int recipeCountOf(UserFolder folder) =>
      isFavoritesFolder(folder) ? _favoriteCount : folder.recipeCount;

  Future<void> load() async {
    try {
      final folders = await _api.getFolders();
      final preferences = await _api.getUserPreferences();
      final favorites = await _api.getFavorites();
      _folders = folders;
      _preferences = preferences;
      _favoriteCount = favorites.length;
      _notify();
    } catch (error, stack) {
      appLog.w('Erreur chargement profil', error: error, stackTrace: stack);
    }
    // À part : un profil de goûts illisible ne doit pas vider le profil.
    try {
      final taste = await _api.getTasteProfile();
      _hasTasteProfile = taste != null && !taste.isEmpty;
      _notify();
    } catch (error, stack) {
      appLog.w('Profil de goûts illisible', error: error, stackTrace: stack);
    }
  }

  /// Après un swipe enregistré depuis le profil.
  void markTasteProfileSaved() {
    _hasTasteProfile = true;
    _notify();
  }

  // Chaque action relit les dossiers, même refusée : l'écran montre alors
  // ce qui est vraiment enregistré. Faux si le serveur ne l'a pas pris.

  Future<bool> createFolder(String label, int colorValue) async {
    final result =
        await _api.createFolder(label: label, colorValue: colorValue);
    await load();
    return result.isSuccess;
  }

  Future<bool> updateFolder(
      UserFolder folder, String label, int colorValue) async {
    if (folder.folderId == null) return false;
    final saved = await _api.updateFolder(folder.folderId!,
        newLabel: label, colorValue: colorValue);
    await load();
    return saved;
  }

  Future<bool> deleteFolder(UserFolder folder) async {
    if (folder.folderId == null) return false;
    final saved = await _api.deleteFolder(folder.folderId!);
    await load();
    return saved;
  }

  Future<void> logout() => _api.logout();

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
