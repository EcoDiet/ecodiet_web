part of '../ecodiet_api.dart';

// Favoris et dossiers, gardés sur l'appareil et synchronisés avec le
// compte (table user_state).
mixin _LibraryApi on _ApiCore {
  // Favoris et dossiers : enregistrés dans Supabase (table user_state),
  // l'appareil en garde une copie qui sert de cache et de mode hors
  // connexion. Préférences et nom ont une seule source : `utilisateurs`.
  static const List<String> _stateKeys = [
    'favorites',
    'folders',
    'folder_recipes',
  ];

  /// Préférences et nom copiés dans user_state avant C6 et pas encore repris
  /// dans `utilisateurs` (échec réseau) : gardés dans le document envoyé,
  /// pour réessayer à la prochaine connexion.
  final Map<String, dynamic> _legacyState = {};

  Future<Map<String, dynamic>> _localStateDocument() async {
    final doc = <String, dynamic>{};
    for (final key in _stateKeys) {
      final raw = await _storage.read(key: _storageKey(key));
      if (raw == null || raw.trim().isEmpty) continue;
      try {
        final value = jsonDecode(raw);
        // Collection vide = clé absente : même document des deux côtés.
        if ((value is List && value.isEmpty) ||
            (value is Map && value.isEmpty)) {
          continue;
        }
        doc[key] = value;
      } catch (error, stack) {
        _logIgnored('_localStateDocument', error, stack, expected: true);
      }
    }
    doc.addAll(_legacyState);
    return doc;
  }

  /// Vrai si les données du compte se synchronisent avec un serveur.
  bool get _syncsAccountState =>
      _currentUser != null &&
      usesSupabaseAccounts &&
      _supabaseAccount!.userId != null;

  /// Document des données du compte sur le serveur ; `null` si illisible.
  Future<Map<String, dynamic>?> _readServerState() =>
      _supabaseAccount!.readState();

  /// Envoie le document des données du compte. Vrai si le serveur l'a pris.
  Future<bool> _writeServerState(Map<String, dynamic> doc) async {
    await _supabaseAccount!.writeState(doc);
    return true;
  }

  /// Récupère les données du compte depuis le serveur (connexion, reprise de
  /// session). Compte encore vide côté serveur : l'appareil y envoie ce
  /// qu'il a déjà.
  @override
  Future<void> _pullServerState() async {
    if (!_syncsAccountState) return;
    try {
      final state = await _readServerState();
      if (state == null) return;
      _legacyState.clear();
      if (state.isEmpty) {
        _lastSyncedState = jsonEncode(<String, dynamic>{});
        if ((await _localStateDocument()).isNotEmpty) await _pushServerState();
        return;
      }
      final migrated = await _migrateLegacyState(state);
      for (final key in _stateKeys) {
        final value = state[key];
        if (value == null) {
          await _storage.delete(key: _storageKey(key));
        } else {
          await _storage.write(key: _storageKey(key), value: jsonEncode(value));
        }
      }
      _resetLocalStateCache();
      _lastSyncedState = jsonEncode(await _localStateDocument());
      // Préférences ou nom repris : le document est réenvoyé sans eux.
      if (migrated) {
        _lastSyncedState = null;
        await _pushServerState();
      }
    } catch (error, stack) {
      _logIgnored('_pullServerState', error, stack);
    }
  }

  /// Avant C6, préférences et nom étaient aussi copiés dans user_state, et
  /// cette copie l'emportait sur `utilisateurs`. On la reprend une fois dans
  /// `utilisateurs`. Vrai si au moins une valeur a été reprise.
  Future<bool> _migrateLegacyState(Map<String, dynamic> state) async {
    var migrated = false;
    final prefs = state['preferences'];
    if (prefs is Map) {
      final allergies = prefs['allergies'];
      final values = {
        'regime': prefs['regime'],
        'allergies': allergies is List
            ? (allergies.map((e) => '$e').toList()..sort())
            : <String>[],
      };
      if (await _updateSupabaseProfile(values)) {
        await _storage.write(
            key: _storageKey('preferences'), value: jsonEncode(values));
        migrated = true;
      } else {
        _legacyState['preferences'] = prefs;
      }
    }
    final identity = state['identity'];
    final user = _currentUser;
    if (identity is Map && user != null) {
      final nom = identity['nom']?.toString();
      final prenom = identity['prenom']?.toString();
      if (await _updateSupabaseProfile({'nom': nom, 'prenom': prenom})) {
        _currentUser = app_models.User(
          userId: user.userId,
          email: user.email,
          nom: nom,
          prenom: prenom,
          photoUrl: user.photoUrl,
        );
        await _saveSession(_currentUser!);
        migrated = true;
      } else {
        _legacyState['identity'] = identity;
      }
    }
    return migrated;
  }

  /// Envoie les données du compte au serveur après une modification. Vrai
  /// si le serveur est à jour (ou s'il n'y a pas de compte à synchroniser).
  Future<bool> _pushServerState() async {
    if (!_syncsAccountState) return true;
    try {
      final doc = await _localStateDocument();
      final encoded = jsonEncode(doc);
      if (encoded == _lastSyncedState) return true;
      if (await _writeServerState(doc)) {
        _lastSyncedState = encoded;
        return true;
      }
    } catch (error, stack) {
      _logIgnored('_pushServerState', error, stack);
    }
    return false;
  }

  @override
  String _storageKey(String suffix) {
    final userKey =
        (_currentUser?.userId ?? _currentUser?.email ?? 'anon').toString();
    return 'bridge_local_${userKey}_$suffix';
  }

  Future<void> _ensureLocalStateLoaded() async {
    if (_localStateLoaded) return;
    try {
      final favRaw = await _storage.read(key: _storageKey('favorites'));
      if (favRaw != null && favRaw.trim().isNotEmpty) {
        final decoded = jsonDecode(favRaw);
        if (decoded is List) {
          _localFavoriteIds = decoded.map((e) => '$e').toSet();
        }
      }

      final foldersRaw = await _storage.read(key: _storageKey('folders'));
      if (foldersRaw != null && foldersRaw.trim().isNotEmpty) {
        final decoded = jsonDecode(foldersRaw);
        if (decoded is List) {
          _localFolders = decoded
              .whereType<Map>()
              .map((m) => Map<String, dynamic>.from(m))
              .toList();
          for (final f in _localFolders) {
            final fid = _toInt(f['folder_id'] ?? f['id']);
            if (fid >= _localNextFolderId) _localNextFolderId = fid + 1;
          }
        }
      }

      final folderRecipesRaw =
          await _storage.read(key: _storageKey('folder_recipes'));
      if (folderRecipesRaw != null && folderRecipesRaw.trim().isNotEmpty) {
        final decoded = jsonDecode(folderRecipesRaw);
        if (decoded is Map) {
          final map = <int, Set<String>>{};
          decoded.forEach((k, v) {
            final id = int.tryParse('$k');
            if (id == null) return;
            if (v is List) {
              map[id] = v.map((e) => '$e').toSet();
            }
          });
          _localFolderRecipes = map;
        }
      }
    } catch (error, stack) {
      _logIgnored('_ensureLocalStateLoaded', error, stack);
      _localFavoriteIds = <String>{};
      _localFolderRecipes = <int, Set<String>>{};
      _localFolders = <Map<String, dynamic>>[];
      _localNextFolderId = 1;
    } finally {
      _localStateLoaded = true;
    }
  }

  /// Vrai si l'appareil et le serveur sont à jour.
  Future<bool> _saveLocalState() async {
    try {
      await _storage.write(
        key: _storageKey('favorites'),
        value: jsonEncode(_localFavoriteIds.toList()),
      );
      await _storage.write(
        key: _storageKey('folders'),
        value: jsonEncode(_localFolders),
      );
      final serializable = <String, List<String>>{};
      _localFolderRecipes.forEach((k, v) {
        serializable['$k'] = v.toList();
      });
      await _storage.write(
        key: _storageKey('folder_recipes'),
        value: jsonEncode(serializable),
      );
      return await _pushServerState();
    } catch (error, stack) {
      _logIgnored('_saveLocalState', error, stack);
      return false;
    }
  }

  @override
  void _resetLocalStateCache() {
    _localStateLoaded = false;
    _localFavoriteIds = <String>{};
    _localFolderRecipes = <int, Set<String>>{};
    _localFolders = <Map<String, dynamic>>[];
    _localNextFolderId = 1;
    _clearCaches();
  }

  /// Retourne les IDs des recettes favorites de l'utilisateur courant
  Future<Set<String>> getFavoriteIds() async {
    if (_currentUser == null) return {};
    await _ensureLocalStateLoaded();
    final ids = <String>{..._localFavoriteIds};
    _localFavoriteIds = ids;
    await _saveLocalState();
    return ids;
  }

  // ============================================================================
  // FAVORIS
  // ============================================================================

  Future<bool> isFavorite(String recetteId) async {
    if (_currentUser == null) return false;
    await _ensureLocalStateLoaded();
    return _localFavoriteIds.contains(recetteId);
  }

  Future<bool> addToFavorites(String recetteId) async {
    if (_currentUser == null) return false;
    await _ensureLocalStateLoaded();
    _localFavoriteIds.add(recetteId);
    return _saveLocalState();
  }

  Future<bool> removeFromFavorites(String recetteId) async {
    if (_currentUser == null) return false;
    await _ensureLocalStateLoaded();
    _localFavoriteIds.remove(recetteId);
    return _saveLocalState();
  }

  /// Bascule le favori. [favorite] : état voulu, quand l'appelant le connaît
  /// déjà (évite de relire les favoris sur le serveur).
  Future<bool> toggleFavorite(String recetteId, {bool? favorite}) async {
    final isFav = favorite != null ? !favorite : await isFavorite(recetteId);
    if (isFav) {
      return await removeFromFavorites(recetteId);
    } else {
      return await addToFavorites(recetteId);
    }
  }

  Future<List<RecettePreview>> getFavorites() async {
    if (_currentUser == null) return [];
    await _ensureLocalStateLoaded();
    await _saveLocalState();
    if (_localFavoriteIds.isEmpty) return [];
    try {
      return await _recettesByIds(_localFavoriteIds);
    } catch (error, stack) {
      _logIgnored('getFavorites', error, stack);
      return [];
    }
  }

  // ============================================================================
  // DOSSIERS
  // ============================================================================

  Future<ApiResult<UserFolder>> createFolder({
    required String label,
    int colorValue = 0xFFF4A259,
  }) async {
    if (_currentUser == null) return ApiResult.error('Non connecté');
    await _ensureLocalStateLoaded();
    final localFolder = <String, dynamic>{
      'folder_id': _localNextFolderId++,
      'user_id': _currentUser!.userId ?? _currentUser!.email,
      'label': label,
      'color': colorValue,
      'recipe_count': 0,
    };
    _localFolders.add(localFolder);
    // Comme les autres actions : réussi seulement si le serveur l'a pris.
    if (!await _saveLocalState()) {
      return ApiResult.error('Dossier non enregistré. Réessaie dans un instant.');
    }
    return ApiResult.success(UserFolder.fromMap(localFolder));
  }

  Future<List<UserFolder>> getFolders() async {
    if (_currentUser == null) return [];
    await _ensureLocalStateLoaded();
    final folders = _localFolders.map((f) {
      final map = Map<String, dynamic>.from(f);
      final fid = _toInt(map['folder_id'] ?? map['id']);
      map['recipe_count'] = (_localFolderRecipes[fid] ?? <String>{}).length;
      return UserFolder.fromMap(map);
    }).toList();
    return folders;
  }

  // Comme pour les favoris : vrai seulement si le serveur a pris la
  // modification. Sinon elle reste sur l'appareil, mais la prochaine
  // connexion la remplacera par l'état du serveur.

  Future<bool> deleteFolder(int folderId) async {
    if (_currentUser == null) return false;
    await _ensureLocalStateLoaded();
    _localFolders.removeWhere((f) => _toInt(f['folder_id']) == folderId);
    _localFolderRecipes.remove(folderId);
    return _saveLocalState();
  }

  Future<bool> updateFolder(
    int folderId, {
    String? newLabel,
    int? colorValue,
  }) async {
    if (_currentUser == null) return false;
    if (newLabel == null && colorValue == null) return true;

    await _ensureLocalStateLoaded();
    for (final f in _localFolders) {
      if (_toInt(f['folder_id']) == folderId) {
        if (newLabel != null) f['label'] = newLabel;
        if (colorValue != null) f['color'] = colorValue;
        break;
      }
    }
    return _saveLocalState();
  }

  Future<bool> addRecipeToFolder(int folderId, String recetteId) async {
    if (_currentUser == null) return false;
    await _ensureLocalStateLoaded();
    final folderExists =
        _localFolders.any((f) => _toInt(f['folder_id']) == folderId);
    if (!folderExists) {
      return false;
    }
    (_localFolderRecipes[folderId] ??= <String>{}).add(recetteId);
    return _saveLocalState();
  }

  Future<bool> removeRecipeFromFolder(int folderId, String recetteId) async {
    if (_currentUser == null) return false;
    await _ensureLocalStateLoaded();
    _localFolderRecipes[folderId]?.remove(recetteId);
    return _saveLocalState();
  }

  Future<List<RecettePreview>> getRecipesInFolder(int folderId) async {
    if (_currentUser == null) return [];
    await _ensureLocalStateLoaded();
    final localIds = _localFolderRecipes[folderId] ?? <String>{};
    if (localIds.isEmpty) return [];
    try {
      return await _recettesByIds(localIds);
    } catch (error, stack) {
      _logIgnored('getRecipesInFolder', error, stack);
      return [];
    }
  }
}
