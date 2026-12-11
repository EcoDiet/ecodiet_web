import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'recipe_publisher.dart';

/// Même règle que la base (migration 20261209180000) : 3 à 30 caractères,
/// lettres sans accent, chiffres, point et tiret bas.
final pseudoPattern = RegExp(r'^[A-Za-z0-9_.]{3,30}$');

/// Message à afficher si [pseudo] n'a pas le bon format, `null` sinon.
String? pseudoFormatError(String pseudo) {
  final p = pseudo.trim();
  if (p.isEmpty) return 'Choisis un pseudo.';
  if (p.length < 3) return '3 caractères au moins.';
  if (p.length > 30) return '30 caractères au plus.';
  if (!pseudoPattern.hasMatch(p)) {
    return 'Lettres sans accent, chiffres, point ou tiret bas, sans espace.';
  }
  return null;
}

const maxBioLength = 300;

/// Échec d'une action sur les profils, avec un message prêt à afficher.
class SocialException implements Exception {
  const SocialException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Ce que tout le monde voit d'un compte : pseudo, bio, photo et compteurs.
class PublicProfile {
  const PublicProfile({
    required this.userId,
    required this.pseudo,
    this.bio = '',
    this.photo,
    this.followerCount = 0,
    this.followingCount = 0,
    this.recipeCount = 0,
    this.official = false,
  });

  factory PublicProfile.fromRow(Map<String, dynamic> row) {
    int count(String key) => (row[key] as num?)?.toInt() ?? 0;
    final photo = (row['photo'] as String?)?.trim();
    return PublicProfile(
      userId: row['user_id'] as String,
      pseudo: row['pseudo'] as String,
      bio: (row['bio'] as String?) ?? '',
      photo: photo == null || photo.isEmpty ? null : photo,
      followerCount: count('nb_abonnes'),
      followingCount: count('nb_abonnements'),
      recipeCount: count('nb_recettes'),
      official: row['officiel'] == true,
    );
  }

  final String userId;
  final String pseudo;
  final String bio;

  /// Chemin dans le bucket `recettes`, ou `null` sans photo.
  final String? photo;
  final int followerCount;
  final int followingCount;
  final int recipeCount;

  /// Compte officiel d'EcoDiet (il publie le catalogue d'origine).
  final bool official;
}

/// Profils publics et abonnements (tables `profils` et `abonnements`).
///
/// Lecture : tout le monde. Écriture du profil : seulement par la fonction
/// `definir_profil`, qui vérifie chaque champ. Abonnements : chacun crée et
/// supprime les siens ; il faut avoir un profil pour s'abonner.
class SocialService {
  SocialService(this._client);

  final SupabaseClient _client;

  /// Change à chaque modification de son profil ou de ses abonnements : les
  /// écrans qui les affichent l'écoutent pour se recharger.
  static final changes = ValueNotifier<int>(0);

  static const _profileColumns = 'user_id, pseudo, photo';

  String? get userId =>
      _client.auth.currentSession == null ? null : _client.auth.currentUser?.id;

  Future<PublicProfile?> profileById(String id) async {
    try {
      final row = await _client
          .from('v_profil')
          .select()
          .eq('user_id', id)
          .maybeSingle();
      return row == null ? null : PublicProfile.fromRow(row);
    } catch (_) {
      throw const SocialException(
          'Profil indisponible : vérifie ta connexion.');
    }
  }

  /// Profil de la personne connectée, ou `null` si elle n'a pas encore de pseudo.
  Future<PublicProfile?> myProfile() async {
    final id = userId;
    return id == null ? null : profileById(id);
  }

  /// Vrai si personne n'utilise ce pseudo (fonction `pseudo_disponible`).
  Future<bool> isPseudoAvailable(String pseudo) async {
    final result =
        await _client.rpc('pseudo_disponible', params: {'p_pseudo': pseudo});
    // Comme à l'inscription : en cas de doute, on laisse continuer, la base
    // refuse de toute façon un pseudo en double.
    return result != false;
  }

  /// Crée ou modifie son profil. [newPhoto] remplace la photo ; [removePhoto]
  /// la retire ; sans l'un ni l'autre, la photo actuelle est gardée.
  Future<void> saveProfile({
    required String pseudo,
    required String bio,
    String? currentPhoto,
    Uint8List? newPhoto,
    bool removePhoto = false,
  }) async {
    final id = userId;
    if (id == null) {
      throw const SocialException('Connecte-toi pour modifier ton profil.');
    }
    String? photo = removePhoto ? null : currentPhoto;
    String? uploaded;
    if (newPhoto != null) {
      final type = RecipePublisher.imageContentType(newPhoto);
      if (type == null) {
        throw const SocialException(
            'Format de photo non pris en charge : choisis une photo JPEG, PNG ou WebP.');
      }
      if (newPhoto.length > RecipePublisher.maxPhotoBytes) {
        throw const SocialException('Photo trop lourde : 5 Mo au plus.');
      }
      uploaded = 'utilisateurs/$id/profil/'
          '${RecipePublisher.randomFileName()}.${RecipePublisher.imageExtensions[type]}';
      try {
        await _client.storage.from(RecipePublisher.bucket).uploadBinary(
              uploaded,
              newPhoto,
              fileOptions:
                  FileOptions(contentType: type, cacheControl: '2592000'),
            );
      } catch (_) {
        throw const SocialException(
            'Envoi de la photo impossible : vérifie ta connexion.');
      }
      photo = uploaded;
    }

    try {
      await _client.rpc('definir_profil', params: {
        'p_pseudo': pseudo.trim(),
        'p_bio': bio.trim(),
        'p_photo': photo,
      });
    } on PostgrestException catch (e) {
      if (uploaded != null) await _removeQuietly(uploaded);
      // Les messages de definir_profil sont écrits pour être affichés.
      throw SocialException(e.message);
    } catch (_) {
      if (uploaded != null) await _removeQuietly(uploaded);
      throw const SocialException(
          'Enregistrement impossible : vérifie ta connexion.');
    }

    // L'ancienne photo ne sert plus.
    if (currentPhoto != null &&
        currentPhoto != photo &&
        currentPhoto.startsWith('utilisateurs/$id/profil/')) {
      await _removeQuietly(currentPhoto);
    }
    changes.value++;
  }

  Future<bool> isFollowing(String otherId) async {
    final id = userId;
    if (id == null) return false;
    final row = await _client
        .from('abonnements')
        .select('suivi_id')
        .eq('abonne_id', id)
        .eq('suivi_id', otherId)
        .maybeSingle();
    return row != null;
  }

  Future<void> follow(String otherId) async {
    try {
      await _client.from('abonnements').insert({'suivi_id': otherId});
      changes.value++;
    } on PostgrestException catch (e) {
      if (e.code == '23505') return; // Déjà abonné.
      throw const SocialException('Abonnement impossible pour le moment.');
    } catch (_) {
      throw const SocialException(
          'Abonnement impossible : vérifie ta connexion.');
    }
  }

  Future<void> unfollow(String otherId) async {
    final id = userId;
    if (id == null) return;
    try {
      await _client
          .from('abonnements')
          .delete()
          .eq('abonne_id', id)
          .eq('suivi_id', otherId);
      changes.value++;
    } catch (_) {
      throw const SocialException(
          'Désabonnement impossible : vérifie ta connexion.');
    }
  }

  /// Identifiants des comptes que [id] suit (sans les profils).
  Future<Set<String>> followingIds(String id) async {
    try {
      final rows = await _client
          .from('abonnements')
          .select('suivi_id')
          .eq('abonne_id', id)
          .limit(2000);
      return {for (final row in rows) '${row['suivi_id']}'};
    } catch (_) {
      throw const SocialException('Fil indisponible : vérifie ta connexion.');
    }
  }

  /// Les comptes qui suivent [id], du plus récent au plus ancien.
  Future<List<PublicProfile>> followers(String id) =>
      _relations('abonne', 'abonnements_abonne_id_fkey', 'suivi_id', id);

  /// Les comptes que [id] suit, du plus récent au plus ancien.
  Future<List<PublicProfile>> following(String id) =>
      _relations('suivi', 'abonnements_suivi_id_fkey', 'abonne_id', id);

  Future<List<PublicProfile>> _relations(
      String alias, String foreignKey, String column, String id) async {
    try {
      final rows = await _client
          .from('abonnements')
          .select('$alias:profils!$foreignKey($_profileColumns)')
          .eq(column, id)
          .order('cree_le', ascending: false)
          .limit(500);
      return [
        for (final row in rows)
          if (row[alias] is Map)
            PublicProfile.fromRow(Map<String, dynamic>.from(row[alias] as Map)),
      ];
    } catch (_) {
      throw const SocialException('Liste indisponible : vérifie ta connexion.');
    }
  }

  Future<void> _removeQuietly(String path) async {
    try {
      await _client.storage.from(RecipePublisher.bucket).remove([path]);
    } catch (_) {}
  }
}
