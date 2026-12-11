part of '../ecodiet_api.dart';

// Profil de goûts (swipe).
mixin _TasteApi on _ApiCore {
  // ============================================================================
  // PROFIL DE GOÛTS (swipe)
  // ============================================================================
  //
  // Source de vérité : les swipes bruts, table Supabase `user_swipe` (envoi)
  // et vue `v_user_swipe_courant` (lecture), seulement pour la personne
  // connectée. L'appareil garde une copie (hors ligne, inscription avant
  // connexion) ; l'envoi est retenté tant qu'il n'a pas réussi
  // (`TasteProfile.needsSync`). Les votes faits à l'inscription, avant la
  // confirmation de l'adresse, restent sur l'appareil et partent à la
  // première connexion.

  /// Clé de stockage local par email : l'inscription enregistre le profil
  /// avant la première connexion.
  String? _tasteStorageKey(String? email) {
    final normalized =
        (email ?? _currentUser?.email ?? '').toLowerCase().trim();
    if (normalized.isEmpty) return null;
    return 'taste_profile_$normalized';
  }

  Future<TasteProfile?> _readLocalTaste(String key) async {
    try {
      final raw = await _storage.read(key: key);
      if (raw == null || raw.trim().isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      return TasteProfile.fromJson(Map<String, dynamic>.from(decoded));
    } catch (error, stack) {
      _logIgnored('getTasteProfile', error, stack);
      return null;
    }
  }

  Future<bool> _writeLocalTaste(String key, TasteProfile profile) async {
    try {
      await _storage.write(key: key, value: jsonEncode(profile.toJson()));
      return true;
    } catch (error, stack) {
      _logIgnored('saveTasteProfile', error, stack);
      return false;
    }
  }

  /// Swipes de l'utilisateur côté serveur ; `null` si le serveur est
  /// injoignable (on garde alors la copie locale).
  Future<List<SwipeVote>?> _fetchRemoteSwipes(app_models.User user) async {
    if (!usesSupabaseAccounts) return null;
    if (_supabaseAccount!.userId != user.userId) return null;
    try {
      final rows = await _supabaseAccount!.readSwipes();
      return rows.map(SwipeVote.fromJson).whereType<SwipeVote>().toList();
    } catch (error, stack) {
      _logIgnored('_fetchRemoteSwipes', error, stack);
      return null;
    }
  }

  /// Envoie les swipes au serveur. Vrai si le serveur les a acceptés.
  Future<bool> _pushSwipes(
    List<SwipeVote> votes, {
    required String userId,
    required String email,
    String source = 'swipe',
  }) async {
    if (votes.isEmpty || !usesSupabaseAccounts) return false;
    // Seule la personne connectée peut enregistrer ses votes (RLS).
    if (_supabaseAccount!.userId != userId) return false;
    // Un vote sans date ne pourrait pas être reconnu au renvoi.
    final dated = votes.where((v) => v.votedAt != null).toList();
    try {
      await _supabaseAccount!
          .writeSwipes(dated.map((v) => v.toJson()).toList(), source: source);
      return dated.length == votes.length;
    } catch (error, stack) {
      _logIgnored('_pushSwipes', error, stack);
      return false;
    }
  }

  /// Profil de goûts de l'utilisateur connecté (`null` s'il n'a pas swipé).
  /// Fusionne la copie locale et les swipes du serveur, et renvoie au
  /// serveur ce qui n'y est pas encore.
  Future<TasteProfile?> getTasteProfile() async {
    final key = _tasteStorageKey(null);
    if (key == null) return null;
    var profile = await _readLocalTaste(key);
    final user = _currentUser;
    if (user == null || user.userId == null) return profile;

    final remote = await _fetchRemoteSwipes(user);
    if (remote != null && remote.isNotEmpty) {
      final local = profile ?? const TasteProfile();
      final merged = mergeVotes(remote, local.votes);
      // Synchronisé si le serveur a déjà tout ce que l'appareil connaît.
      final serverHasAll = local.votes.every((v) => remote
          .any((r) => r.recipeId == v.recipeId && r.verdict == v.verdict));
      profile = local.copyWith(
        votes: merged,
        syncedAt: serverHasAll ? (local.syncedAt ?? DateTime.now()) : null,
        clearSyncedAt: !serverHasAll,
      );
    }

    if (profile != null && profile.needsSync) {
      final ok = await _pushSwipes(profile.votes,
          userId: user.userId!, email: user.email);
      if (ok) profile = profile.copyWith(syncedAt: DateTime.now());
    }
    if (profile != null) await _writeLocalTaste(key, profile);
    return profile;
  }

  /// Enregistre le profil : sur l'appareil, puis ses swipes sur le serveur
  /// si l'utilisateur est connu. `email` / `userId` servent à l'inscription,
  /// avant la première connexion. Renvoie le profil tel qu'enregistré
  /// (`syncedAt` renseigné si le serveur a accepté).
  Future<TasteProfile> saveTasteProfile(
    TasteProfile profile, {
    String? email,
    String? userId,
    String source = 'swipe',
  }) async {
    final key = _tasteStorageKey(email);
    final mail = (email ?? _currentUser?.email ?? '').trim();
    final uid = userId ?? _currentUser?.userId;
    var saved = profile;
    if (saved.needsSync && uid != null && mail.isNotEmpty) {
      final ok = await _pushSwipes(saved.votes,
          userId: uid, email: mail, source: source);
      if (ok) saved = saved.copyWith(syncedAt: DateTime.now());
    }
    if (key != null) await _writeLocalTaste(key, saved);
    return saved;
  }
}
