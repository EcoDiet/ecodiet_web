import 'package:flutter/foundation.dart';

import '../../models/user.dart';
import '../../services/ecodiet_api.dart';
import '../create_account/onboarding_options.dart';
import '../home/home_controller.dart';
import '../../utils/app_log.dart';
import '../../utils/text_labels.dart' show preferencesUnavailableMessage;

/// Nom affiché : prénom et nom, sinon la partie locale de l'e-mail.
String profileDisplayName(User? user) {
  if (user == null) return 'Utilisateur';
  final fullName =
      '${(user.firstName ?? '').trim()} ${(user.lastName ?? '').trim()}'.trim();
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

/// Saisie de la boîte « Modifier le profil ». [preferencesKnown] : faux si
/// régime et allergies n'ont pas pu être lus ; ils sont alors vides faute de
/// mieux, et ne doivent être ni proposés ni enregistrés.
typedef ProfileEdit = ({
  String firstName,
  String lastName,
  String? diet,
  Set<String> allergies,
  bool preferencesKnown,
});

/// État et actions de la page profil. L'API est injectable pour les tests.
class ProfileController extends ChangeNotifier {
  ProfileController({EcoDietApi? api}) : _api = api ?? EcoDietApi();

  final EcoDietApi _api;
  bool _disposed = false;

  List<UserFolder> _folders = [];

  /// `null` tant qu'elles n'ont pas été lues.
  UserPreferences? _preferences;
  bool _preferencesUnavailable = false;
  int _favoriteCount = 0;
  bool _hasTasteProfile = false;

  List<UserFolder> get folders => _folders;
  int get favoriteCount => _favoriteCount;

  /// Vrai si régime et allergies n'ont pas pu être lus : à ne pas confondre
  /// avec « aucune préférence ».
  bool get preferencesUnavailable => _preferencesUnavailable;

  /// L'utilisateur a déjà fait le swipe de goûts.
  bool get hasTasteProfile => _hasTasteProfile;

  String get displayName => profileDisplayName(_api.currentUser);
  String get displayEmail => profileDisplayEmail(_api.currentUser);
  String get avatar => avatarLetter(displayName);
  String get profileTag {
    if (_preferencesUnavailable) return preferencesUnavailableMessage;
    final rows = displayPreferences;
    return rows.isEmpty ? 'Aucune préférence' : rows.first.value;
  }

  /// Préférences avec des libellés lisibles (« Végétarien », « Gluten »).
  List<PreferenceRow> get displayPreferences => [
        if (_preferences?.diet case final diet?)
          (label: 'Régime', value: dietCodeLabel(diet)),
        if (_preferences?.allergies case final allergies?
            when allergies.isNotEmpty)
          (label: 'Allergènes', value: allergyCodesLabel(allergies)),
      ];

  /// Valeurs actuelles, pour pré-remplir la boîte de modification.
  ProfileEdit get currentEdit {
    final user = _api.currentUser;
    return (
      firstName: (user?.firstName ?? '').trim(),
      lastName: (user?.lastName ?? '').trim(),
      diet: _preferences?.diet,
      allergies: allergyCodes(_preferences?.allergies ?? const {}),
      preferencesKnown: _preferences != null,
    );
  }

  /// Enregistre nom, régime et allergies, puis recharge le profil. Les
  /// recommandations de l'accueil sont recalculées au prochain affichage.
  ///
  /// [initial] : valeurs montrées à l'ouverture de la boîte. Régime et
  /// allergies ne partent que s'ils ont été lus et changés par la personne :
  /// changer son prénom ne doit jamais les effacer.
  Future<bool> saveProfile(ProfileEdit edit,
      {required ProfileEdit initial}) async {
    if (_api.currentUser == null) return false;
    if (edit.firstName != initial.firstName ||
        edit.lastName != initial.lastName) {
      final result = await _api.updateProfile(
          firstName: edit.firstName, lastName: edit.lastName);
      if (!result.isSuccess) return false;
    }
    final known = initial.preferencesKnown;
    final dietChanged = known && edit.diet != initial.diet;
    final allergiesChanged =
        known && !setEquals(edit.allergies, initial.allergies);
    final saved = !(dietChanged || allergiesChanged) ||
        await _api.saveUserPreferences(
          diet: edit.diet,
          allergies: edit.allergies,
          dietChanged: dietChanged,
          allergiesChanged: allergiesChanged,
        );
    HomeController.invalidateCache();
    await load();
    return saved;
  }

  Future<void> load() async {
    try {
      final folders = await _api.getFolders();
      final preferences = await _readPreferences();
      final favorites = await _api.getFavorites();
      _folders = folders;
      _preferences = preferences;
      _preferencesUnavailable = preferences == null;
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

  /// `null` si elles sont illisibles : le reste du profil s'affiche.
  Future<UserPreferences?> _readPreferences() async {
    try {
      return await _api.getUserPreferences();
    } catch (error, stack) {
      appLog.w('Préférences illisibles', error: error, stackTrace: stack);
      return null;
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
