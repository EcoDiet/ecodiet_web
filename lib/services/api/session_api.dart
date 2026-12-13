part of '../ecodiet_api.dart';

// Session, compte et profil : connexion, inscription, mot de passe,
// nom, objectif et préférences.
mixin _SessionApi on _ApiCore {
  // Les clés de stockage gardent leur nom d'origine (« bridge ») : les
  // changer ferait perdre les sessions et les données déjà enregistrées sur
  // les appareils (voir aussi _storageKey).
  static const String _sessionUserKey = 'bridge_session_user';
  // Clé laissée sur les appareils par une ancienne règle, « déconnexion après
  // 2 heures sans activité ». La session Supabase fait foi : la clé n'est plus
  // écrite, seulement effacée.
  static const String _legacyActivityKey = 'bridge_session_last_activity';

  /// Compte dont l'objectif est déjà dans [currentGoal].
  String? _goalLoadedFor;

  /// Lecture en cours de la ligne `utilisateurs` : l'accueil demande en même
  /// temps l'objectif et les préférences, une seule requête part.
  Future<Map<String, dynamic>?>? _profileRequest;

  /// Compte pour lequel [_profileRequest] est partie.
  String? _profileRequestFor;

  /// Change à chaque lecture et à chaque modification du profil : une réponse
  /// partie avant une modification ne compte plus.
  int _profileVersion = 0;

  /// À appeler après chaque envoi, même en échec : le serveur a pu prendre la
  /// modification sans que sa réponse arrive.
  void _outdateProfileReads() {
    _profileVersion++;
    _profileRequest = null;
  }

  Future<Map<String, dynamic>?> _readProfileRow() {
    final id = supabaseUserId;
    final pending = _profileRequest;
    if (pending != null && _profileRequestFor == id) return pending;
    final version = ++_profileVersion;
    _profileRequestFor = id;
    return _profileRequest = _fetchProfileRow(id, version).whenComplete(() {
      if (version == _profileVersion) _profileRequest = null;
    });
  }

  /// Lit la ligne du compte [id] et met à jour les copies de l'appareil.
  /// Compte changé pendant la lecture : erreur, pour que personne ne reçoive
  /// l'objectif, le régime ou les allergies d'un autre.
  Future<Map<String, dynamic>?> _fetchProfileRow(
      String? id, int version) async {
    void checkSameAccount() {
      if (supabaseUserId == id) return;
      throw const AccountException('Compte changé pendant la lecture.');
    }

    final row = await _supabaseAccount!.profile();
    checkSameAccount();
    // Profil modifié pendant la lecture : la réponse est peut-être ancienne.
    if (version != _profileVersion) return _readProfileRow();
    if (row == null) return null;
    // Lancées ensemble : une modification faite pendant ces écritures passe
    // après elles, et n'est donc pas recouverte.
    await Future.wait([
      _applyProfileNames(row),
      if (!_preferencesMigrationPending)
        _keepPreferences(id, _preferencesOf(row['regime'], row['allergies'])),
    ]);
    checkSameAccount();
    if (version != _profileVersion) return _readProfileRow();
    return row;
  }

  /// Nom et prénom : la ligne `utilisateurs` fait foi. Chaque relecture du
  /// profil (objectif, préférences) les reporte sur la personne connectée
  /// et sur sa copie de l'appareil, qui ne sert qu'hors connexion : un nom
  /// changé ailleurs s'affiche sans se reconnecter. Une colonne absente de
  /// la ligne ne change rien.
  Future<void> _applyProfileNames(Map<String, dynamic> row) async {
    final user = _currentUser;
    if (user == null || user.userId != supabaseUserId) return;
    String? text(String key) {
      if (!row.containsKey(key)) {
        return key == 'nom' ? user.lastName : user.firstName;
      }
      final value = row[key]?.toString().trim() ?? '';
      return value.isEmpty ? null : value;
    }

    final lastName = text('nom');
    final firstName = text('prenom');
    if (lastName == user.lastName && firstName == user.firstName) return;
    _currentUser = app_models.User(
      userId: user.userId,
      email: user.email,
      lastName: lastName,
      firstName: firstName,
    );
    await _saveSession(_currentUser!);
  }

  /// Vrai si l'on peut choisir son objectif (compte Supabase connecté).
  bool get canSetGoal => supabaseUserId != null;

  /// Lit l'objectif de la personne connectée dans `utilisateurs` et le met
  /// dans [currentGoal] (une fois par compte, sauf avec [force]).
  Future<UserGoal?> loadGoal({bool force = false}) async {
    final id = supabaseUserId;
    if (id == null) {
      _goalLoadedFor = null;
      currentGoal.value = null;
      return null;
    }
    if (!force && _goalLoadedFor == id) return currentGoal.value;
    try {
      final row = await _readProfileRow();
      currentGoal.value = UserGoal.fromCode(row?['objectif']?.toString());
      _goalLoadedFor = id;
    } catch (error, stack) {
      _logIgnored('loadGoal', error, stack);
    }
    return currentGoal.value;
  }

  /// Enregistre l'objectif de la personne connectée ; faux en cas d'échec.
  Future<bool> saveGoal(UserGoal goal) async {
    final id = supabaseUserId;
    if (id == null) return false;
    try {
      await _supabaseAccount!.updateProfile({'objectif': goal.code});
      currentGoal.value = goal;
      _goalLoadedFor = id;
      return true;
    } catch (error, stack) {
      _logIgnored('saveGoal', error, stack);
      return false;
    } finally {
      _outdateProfileReads();
    }
  }

  @override
  Future<void> _saveSession(app_models.User user) async {
    try {
      await _storage.write(
        key: _sessionUserKey,
        value: jsonEncode({
          'user_id': user.userId,
          'email': user.email,
          'nom': user.lastName,
          'prenom': user.firstName,
        }),
      );
    } catch (error, stack) {
      _logIgnored('_saveSession', error, stack);
    }
  }

  /// Efface la copie du régime et des allergies de [userId], quand cette
  /// personne quitte l'appareil : ce sont des données de santé, l'appareil
  /// peut être partagé. Elle est refaite à la reconnexion.
  Future<void> _forgetPreferences(String? userId) async {
    _forgetLegacyState();
    if (userId == null) return;
    try {
      await _storage.delete(key: _storageKey('preferences', userId: userId));
    } catch (error, stack) {
      _logIgnored('_forgetPreferences', error, stack);
    }
  }

  /// Identifiant gardé avec la session sur l'appareil, ou `null`.
  Future<String?> _storedUserId() async {
    try {
      final raw = await _storage.read(key: _sessionUserKey);
      if (raw == null || raw.trim().isEmpty) return null;
      final decoded = jsonDecode(raw);
      return decoded is Map ? decoded['user_id']?.toString() : null;
    } catch (error, stack) {
      // Session illisible : personne à oublier, la connexion continue.
      _logIgnored('_storedUserId', error, stack);
      return null;
    }
  }

  /// Ferme la session de [userId].
  Future<void> _clearSession(String? userId) async {
    await _forgetPreferences(userId);
    try {
      _lastSyncedState = null;
      await _storage.delete(key: _sessionUserKey);
      await _storage.delete(key: _legacyActivityKey);
    } catch (error, stack) {
      _logIgnored('_clearSession', error, stack);
    }
    try {
      if (_supabaseAccount?.userId != null) await _supabaseAccount!.signOut();
    } catch (error, stack) {
      _logIgnored('_clearSession', error, stack);
    }
  }

  /// Reprend la session gardée sur l'appareil. Vrai si quelqu'un est connecté.
  Future<bool> restoreSession() async {
    try {
      final rawUser = await _storage.read(key: _sessionUserKey);
      if (rawUser == null || rawUser.trim().isEmpty) return false;

      final decoded = jsonDecode(rawUser);
      if (decoded is! Map) return false;
      final map = Map<String, dynamic>.from(decoded);
      final email = (map['email'] ?? '').toString().trim();
      if (email.isEmpty) return false;
      if (usesSupabaseAccounts &&
          _supabaseAccount!.userId != map['user_id']?.toString()) {
        // Session Supabase expirée, ou ouverte pour un autre compte.
        await _clearSession(map['user_id']?.toString());
        _currentUser = null;
        return false;
      }

      _currentUser = app_models.User(
        userId: map['user_id']?.toString(),
        email: email,
        lastName: map['nom']?.toString(),
        firstName: map['prenom']?.toString(),
      );
      _resetLocalStateCache();
      await _pullServerState();
      return true;
    } catch (error, stack) {
      _logIgnored('restoreSession', error, stack);
      return false;
    }
  }

  /// Demande un lien de réinitialisation par e-mail. `null` si la demande
  /// est partie (le service répond pareil que le compte existe ou non),
  /// sinon le message d'erreur.
  Future<String?> requestPasswordReset(String email) async {
    if (usesSupabaseAccounts) {
      try {
        await _supabaseAccount!.requestPasswordReset(email.trim().toLowerCase(),
            redirectTo: _appRedirectUrl);
        return null;
      } on AccountException catch (e) {
        return e.message;
      } catch (error, stack) {
        _logIgnored('requestPasswordReset', authErrorForLog(error), stack);
        return 'Service injoignable : $error';
      }
    }
    return 'Réinitialisation indisponible pour le moment.';
  }

  /// Enregistre le nouveau mot de passe choisi depuis le lien reçu par e-mail.
  /// `null` si c'est fait, sinon le message d'erreur.
  Future<String?> confirmPasswordReset(String token, String password) async {
    if (usesSupabaseAccounts) {
      try {
        await _supabaseAccount!.confirmPasswordReset(token, password.trim());
        return null;
      } on AccountException catch (e) {
        return e.message;
      } catch (error, stack) {
        _logIgnored('confirmPasswordReset', authErrorForLog(error), stack);
        return 'Service injoignable : $error';
      }
    }
    return 'Réinitialisation indisponible pour le moment.';
  }

  /// Ligne du profil Supabase, objectif compris.
  Future<Map<String, dynamic>?> _supabasePreferencesRow() async {
    final row = await _readProfileRow();
    if (row == null) return null;
    // Même ligne que l'objectif : inutile de la relire pour lui.
    currentGoal.value = UserGoal.fromCode(row['objectif']?.toString());
    _goalLoadedFor = supabaseUserId;
    return row;
  }

  /// Recopie une modification du profil dans la table `utilisateurs`.
  /// Vrai si Supabase a pris la modification.
  @override
  Future<bool> _updateSupabaseProfile(Map<String, dynamic> values) async {
    if (!usesSupabaseAccounts) return false;
    try {
      await _supabaseAccount!.updateProfile(values);
      return true;
    } catch (error, stack) {
      _logIgnored('_updateSupabaseProfile', error, stack);
      return false;
    } finally {
      _outdateProfileReads();
    }
  }

  /// Obtient l'utilisateur actuellement connecté
  app_models.User? get currentUser => _currentUser;
  bool get isLoggedIn => _currentUser != null;

  // ============================================================================
  // AUTHENTIFICATION
  // ============================================================================

  /// Inscription d'un nouvel utilisateur
  Future<ApiResult<app_models.User>> register({
    required String email,
    required String password,
    String? lastName,
    String? firstName,
    String? pseudo,
    Map<String, dynamic>? profile,
  }) async {
    final normalizedEmail = email.toLowerCase().trim();
    final safeLastName = (lastName ?? '').trim();
    final safeFirstName = (firstName ?? '').trim();
    final safePassword = password.trim();
    final safePseudo = (pseudo ?? '').trim();
    if (normalizedEmail.isEmpty ||
        safePassword.isEmpty ||
        safeLastName.isEmpty ||
        safeFirstName.isEmpty ||
        safePseudo.isEmpty) {
      return ApiResult.error(
        'Nom, prénom, pseudo, e-mail et mot de passe sont requis.',
      );
    }
    if (!usesSupabaseAccounts) {
      return ApiResult.error('Inscription indisponible pour le moment.');
    }
    return _registerWithSupabase(
      email: normalizedEmail,
      password: safePassword,
      metadata: {
        if (profile != null) ...profile,
        'nom': safeLastName,
        'prenom': safeFirstName,
        'pseudo': safePseudo,
      },
    );
  }

  /// Connexion d'un utilisateur
  Future<ApiResult<app_models.User>> login({
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.toLowerCase().trim();
    final rawPassword = password.trim();
    if (!usesSupabaseAccounts) {
      return ApiResult.error('Connexion indisponible pour le moment.');
    }
    return _loginWithSupabase(normalizedEmail, rawPassword);
  }

  Future<ApiResult<app_models.User>> _registerWithSupabase({
    required String email,
    required String password,
    required Map<String, dynamic> metadata,
  }) async {
    _lastSignupNeedsEmailConfirmation = false;
    try {
      final outcome = await _supabaseAccount!.signUp(
        email: email,
        password: password,
        metadata: metadata,
        redirectTo: _appRedirectUrl,
      );
      _lastSignupNeedsEmailConfirmation = outcome.needsConfirmation;
      _currentUser = null;
      _resetLocalStateCache();
      return ApiResult.success(app_models.User(
        userId: outcome.userId,
        email: email,
        lastName: metadata['nom']?.toString(),
        firstName: metadata['prenom']?.toString(),
      ));
    } on AccountException catch (e) {
      return ApiResult.error(e.message);
    } catch (error, stack) {
      _logIgnored('_registerWithSupabase', authErrorForLog(error), stack);
      return ApiResult.error('Service d\'inscription injoignable : $error');
    }
  }

  Future<ApiResult<app_models.User>> _loginWithSupabase(
      String email, String password) async {
    final account = _supabaseAccount!;
    try {
      final id = await account.signIn(email: email, password: password);
      Map<String, dynamic>? profile;
      try {
        profile = await account.profile();
      } catch (error, stack) {
        _logIgnored('_loginWithSupabase', error, stack);
      }
      String? text(String key) {
        final value = profile?[key]?.toString().trim() ?? '';
        return value.isEmpty ? null : value;
      }

      // Session précédente expirée, jamais fermée par « Déconnexion ».
      final previousId = _currentUser?.userId ?? await _storedUserId();
      _currentUser = app_models.User(
        userId: id,
        email: account.email ?? email,
        lastName: text('nom'),
        firstName: text('prenom'),
      );
      if (previousId != id) await _forgetPreferences(previousId);
      if (profile != null) {
        currentGoal.value = UserGoal.fromCode(text('objectif'));
        _goalLoadedFor = id;
        await _keepPreferences(
            id, _preferencesOf(profile['regime'], profile['allergies']));
      }
      await _pullServerState();
      await _saveSession(_currentUser!);
      _resetLocalStateCache();
      return ApiResult.success(_currentUser!);
    } on AccountException catch (e) {
      return ApiResult.error(e.message);
    } catch (error, stack) {
      _logIgnored('_loginWithSupabase', authErrorForLog(error), stack);
      return ApiResult.error('Service de connexion injoignable : $error');
    }
  }

  /// Déconnexion
  Future<void> logout() async {
    final userId = _currentUser?.userId;
    _currentUser = null;
    _goalLoadedFor = null;
    currentGoal.value = null;
    await _clearSession(userId);
    FavoritesService().clear();
    _resetLocalStateCache();
    return;
  }

  /// Met à jour le profil utilisateur
  Future<ApiResult<app_models.User>> updateProfile({
    String? lastName,
    String? firstName,
  }) async {
    if (_currentUser == null) {
      return ApiResult.error('Non connecté');
    }

    // Nom : une seule source, la table `utilisateurs`.
    final updated = app_models.User(
      userId: _currentUser!.userId,
      email: _currentUser!.email,
      lastName: lastName ?? _currentUser!.lastName,
      firstName: firstName ?? _currentUser!.firstName,
    );
    if (!await _updateSupabaseProfile(
        {'nom': updated.lastName, 'prenom': updated.firstName})) {
      return ApiResult.error('Nom non enregistré. Réessaie dans un instant.');
    }
    _currentUser = updated;
    await _saveSession(updated);
    return ApiResult.success(updated);
  }

  /// Régime et allergies du profil. Source unique : `utilisateurs` ; la
  /// copie de l'appareil, refaite à chaque lecture, ne sert que si la base
  /// est injoignable (hors connexion).
  ///
  /// Ni l'une ni l'autre : lance une [AccountException], jamais des
  /// préférences vides. Elles voudraient dire « aucune allergie ».
  Future<UserPreferences> getUserPreferences() async {
    final id = _currentUser?.userId;
    if (_currentUser == null) return const UserPreferences();
    try {
      final row = id != null && id == supabaseUserId
          ? await _supabasePreferencesRow()
          : null;
      if (row != null) return _preferencesOf(row['regime'], row['allergies']);
    } catch (error, stack) {
      _logIgnored('getUserPreferences', error, stack);
    }
    // Compte changé entre-temps : la copie serait celle d'un autre.
    final local =
        _currentUser?.userId == id ? await _readLocalPreferences() : null;
    if (local != null) return _preferencesOf(local.diet, local.allergies);
    throw const AccountException(
        'Préférences indisponibles : vérifie ta connexion.');
  }

  /// Allergies en liste (`text[]`) ou en chaîne « a,b » : les deux formes
  /// existent dans les données.
  static UserPreferences _preferencesOf(Object? diet, Object? allergies) {
    final parts = allergies is List ? allergies : [allergies ?? ''];
    final codes = {
      for (final part in parts)
        for (final code in '$part'.split(RegExp(r'[,;/|]')))
          if (code.trim().isNotEmpty) code.trim(),
    };
    final r = (diet ?? '').toString().trim();
    return UserPreferences(diet: r.isEmpty ? null : r, allergies: codes);
  }

  /// Enregistre le régime et les allergies (codes des options d'inscription,
  /// ex. `vegetarian`, `gluten`) pour l'utilisateur connecté, dans la table
  /// `utilisateurs`, puis dans la copie de l'appareil. Faux si Supabase n'a
  /// pas pris la modification : la copie reste alors celle d'avant.
  ///
  /// [dietChanged] ou [allergiesChanged] faux : cette valeur n'est pas
  /// envoyée. Elle vient peut-être d'une vieille copie de l'appareil, et
  /// effacerait ce qui a été ajouté ailleurs.
  Future<bool> saveUserPreferences({
    required String? diet,
    required Set<String> allergies,
    bool dietChanged = true,
    bool allergiesChanged = true,
  }) async {
    final id = _currentUser?.userId;
    if (id == null || id != supabaseUserId) return false;
    final saved = await _updateSupabaseProfile({
      if (dietChanged) 'regime': diet,
      if (allergiesChanged) 'allergies': allergies.toList()..sort(),
    });
    if (!saved) return false;
    // Valeur non envoyée : la copie garde la sienne.
    final kept = await _readLocalPreferences();
    await _keepPreferences(
        id,
        UserPreferences(
          diet: dietChanged || kept == null ? diet : kept.diet,
          allergies: allergiesChanged || kept == null
              ? allergies
              : kept.allergies.toSet(),
        ));
    return true;
  }

  /// Copie de l'appareil, pour le mode hors connexion. Rien n'est écrit si
  /// [userId] n'est plus la personne connectée. Un échec est sans
  /// conséquence : la prochaine lecture refait la copie.
  @override
  Future<void> _keepPreferences(
      String? userId, UserPreferences preferences) async {
    if (userId == null || _currentUser?.userId != userId) return;
    final key = _storageKey('preferences');
    try {
      await _storage.write(
        key: key,
        value: jsonEncode({
          'regime': preferences.diet,
          'allergies': preferences.allergies.toList()..sort(),
        }),
      );
      // Sur le web, une écriture peut finir après un effacement : déconnexion
      // pendant ce temps, la copie ne doit pas revenir.
      if (_currentUser?.userId != userId) await _storage.delete(key: key);
    } catch (error, stack) {
      _logIgnored('_keepPreferences', error, stack);
    }
  }

  Future<({String? diet, List<String> allergies})?>
      _readLocalPreferences() async {
    if (_currentUser == null) return null;
    try {
      final raw = await _storage.read(key: _storageKey('preferences'));
      if (raw == null || raw.trim().isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final diet = decoded['regime']?.toString();
      final allergies = decoded['allergies'];
      return (
        diet: (diet == null || diet.isEmpty) ? null : diet,
        allergies: allergies is List
            ? allergies.map((e) => '$e').toList()
            : <String>[],
      );
    } catch (error, stack) {
      _logIgnored('_readLocalPreferences', error, stack);
      return null;
    }
  }

  Future<bool> isPseudoAvailable(String pseudo) async {
    final normalized = pseudo.trim().toLowerCase();
    if (normalized.isEmpty) return false;

    if (usesSupabaseAccounts) {
      try {
        return await _supabaseAccount!.isPseudoAvailable(normalized);
      } catch (error, stack) {
        _logIgnored('isPseudoAvailable', error, stack);
        return true;
      }
    }
    // Sans comptes Supabase, pas d'inscription possible : rien à vérifier.
    return true;
  }
}
