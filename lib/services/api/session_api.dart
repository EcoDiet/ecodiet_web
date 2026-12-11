part of '../ecodiet_api.dart';

// Session, compte et profil : connexion, inscription, mot de passe,
// nom, objectif et préférences.
mixin _SessionApi on _ApiCore {
  // Les clés de stockage gardent leur nom d'origine (« bridge ») : les
  // changer ferait perdre les sessions et les données déjà enregistrées sur
  // les appareils (voir aussi _storageKey).
  static const String _sessionUserKey = 'bridge_session_user';
  // Ancienne règle « déconnexion après 2 heures sans activité » (retirée en
  // C6, décision D5 : la session Supabase fait foi). La clé est seulement
  // effacée des appareils.
  static const String _legacyActivityKey = 'bridge_session_last_activity';

  /// Compte dont l'objectif est déjà dans [currentGoal].
  String? _goalLoadedFor;

  /// Lecture en cours de la ligne `utilisateurs` : l'accueil demande en même
  /// temps l'objectif et les préférences, une seule requête part.
  Future<Map<String, dynamic>?>? _profileRequest;

  Future<Map<String, dynamic>?> _readProfileRow() =>
      _profileRequest ??= _supabaseAccount!.profile().then((row) async {
        if (row != null) await _applyProfileNames(row);
        return row;
      }).whenComplete(() => _profileRequest = null);

  /// Nom et prénom : la ligne `utilisateurs` fait foi. Chaque relecture du
  /// profil (objectif, préférences) les reporte sur la personne connectée
  /// et sur sa copie de l'appareil, qui ne sert qu'hors connexion : un nom
  /// changé ailleurs s'affiche sans se reconnecter. Une colonne absente de
  /// la ligne ne change rien.
  Future<void> _applyProfileNames(Map<String, dynamic> row) async {
    final user = _currentUser;
    if (user == null || user.userId != supabaseUserId) return;
    String? text(String key) {
      if (!row.containsKey(key)) return key == 'nom' ? user.nom : user.prenom;
      final value = row[key]?.toString().trim() ?? '';
      return value.isEmpty ? null : value;
    }

    final nom = text('nom');
    final prenom = text('prenom');
    if (nom == user.nom && prenom == user.prenom) return;
    _currentUser = app_models.User(
      userId: user.userId,
      email: user.email,
      nom: nom,
      prenom: prenom,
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
          'nom': user.nom,
          'prenom': user.prenom,
        }),
      );
    } catch (error, stack) {
      _logIgnored('_saveSession', error, stack);
    }
  }

  Future<void> _clearSession() async {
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
        await _clearSession();
        _currentUser = null;
        return false;
      }

      _currentUser = app_models.User(
        userId: map['user_id']?.toString(),
        email: email,
        nom: map['nom']?.toString(),
        prenom: map['prenom']?.toString(),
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
    String? nom,
    String? prenom,
    String? pseudo,
    Map<String, dynamic>? profile,
  }) async {
    final normalizedEmail = email.toLowerCase().trim();
    final safeNom = (nom ?? '').trim();
    final safePrenom = (prenom ?? '').trim();
    final safePassword = password.trim();
    final safePseudo = (pseudo ?? '').trim();
    if (normalizedEmail.isEmpty ||
        safePassword.isEmpty ||
        safeNom.isEmpty ||
        safePrenom.isEmpty ||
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
        'nom': safeNom,
        'prenom': safePrenom,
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
        nom: metadata['nom']?.toString(),
        prenom: metadata['prenom']?.toString(),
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

      _currentUser = app_models.User(
        userId: id,
        email: account.email ?? email,
        nom: text('nom'),
        prenom: text('prenom'),
      );
      if (profile != null) {
        currentGoal.value = UserGoal.fromCode(text('objectif'));
        _goalLoadedFor = id;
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
    _currentUser = null;
    _goalLoadedFor = null;
    currentGoal.value = null;
    await _clearSession();
    FavoritesService().clear();
    _resetLocalStateCache();
    return;
  }

  /// Met à jour le profil utilisateur
  Future<ApiResult<app_models.User>> updateProfile({
    String? nom,
    String? prenom,
  }) async {
    if (_currentUser == null) {
      return ApiResult.error('Non connecté');
    }

    // Nom : une seule source, la table `utilisateurs`.
    final updated = app_models.User(
      userId: _currentUser!.userId,
      email: _currentUser!.email,
      nom: nom ?? _currentUser!.nom,
      prenom: prenom ?? _currentUser!.prenom,
    );
    if (!await _updateSupabaseProfile(
        {'nom': updated.nom, 'prenom': updated.prenom})) {
      return ApiResult.error('Nom non enregistré. Réessaie dans un instant.');
    }
    _currentUser = updated;
    await _saveSession(updated);
    return ApiResult.success(updated);
  }

  /// Régime et allergies du profil. Source unique : `utilisateurs` ; la
  /// copie de l'appareil ne sert que si la base est injoignable (hors
  /// connexion).
  Future<UserPreferences> getUserPreferences() async {
    try {
      final row = usesSupabaseAccounts ? await _supabasePreferencesRow() : null;
      if (row != null) {
        return _preferencesOf(row['regime'], row['allergies']);
      }
    } catch (error, stack) {
      _logIgnored('getUserPreferences', error, stack);
    }
    final local = await _readLocalPreferences();
    if (local == null) return const UserPreferences();
    return _preferencesOf(local.regime, local.allergies);
  }

  /// Allergies en liste (`text[]`) ou en chaîne « a,b » : les deux formes
  /// existent dans les données.
  static UserPreferences _preferencesOf(Object? regime, Object? allergies) {
    final parts = allergies is List ? allergies : [allergies ?? ''];
    final codes = {
      for (final part in parts)
        for (final code in '$part'.split(RegExp(r'[,;/|]')))
          if (code.trim().isNotEmpty) code.trim(),
    };
    final r = (regime ?? '').toString().trim();
    return UserPreferences(regime: r.isEmpty ? null : r, allergies: codes);
  }

  /// Enregistre le régime et les allergies (codes des options d'inscription,
  /// ex. `vegetarian`, `gluten`) pour l'utilisateur connecté, dans la table
  /// `utilisateurs` (l'appareil en garde une copie pour le mode hors
  /// connexion). Faux si Supabase n'a pas pris la modification.
  Future<bool> saveUserPreferences({
    required String? regime,
    required Set<String> allergies,
  }) async {
    if (_currentUser == null) return false;
    try {
      await _storage.write(
        key: _storageKey('preferences'),
        value: jsonEncode({
          'regime': regime,
          'allergies': (allergies.toList()..sort()),
        }),
      );
      return await _updateSupabaseProfile(
          {'regime': regime, 'allergies': allergies.toList()..sort()});
    } catch (error, stack) {
      _logIgnored('saveUserPreferences', error, stack);
      return false;
    }
  }

  Future<({String? regime, List<String> allergies})?>
      _readLocalPreferences() async {
    if (_currentUser == null) return null;
    try {
      final raw = await _storage.read(key: _storageKey('preferences'));
      if (raw == null || raw.trim().isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final regime = decoded['regime']?.toString();
      final allergies = decoded['allergies'];
      return (
        regime: (regime == null || regime.isEmpty) ? null : regime,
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
