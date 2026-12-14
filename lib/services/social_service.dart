import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/public_profile.dart';
import '../utils/app_log.dart';
import 'photo_storage.dart';
import 'supabase_catalog.dart' show supabaseMaxRows;
import 'supabase_client_x.dart';

const maxBioLength = 300;

/// Échec d'une action sur les profils, avec un message prêt à afficher.
class SocialException implements Exception {
  const SocialException(this.message);
  final String message;

  @override
  String toString() => message;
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

  String? get userId => _client.signedInUserId;

  Future<PublicProfile?> profileById(String id) async {
    try {
      final row = await _client
          .from('v_profil')
          .select()
          .eq('user_id', id)
          .maybeSingle();
      return row == null ? null : PublicProfile.fromRow(row);
    } catch (error, stack) {
      appLog.w('Profil public non lu', error: error, stackTrace: stack);
      throw const SocialException(
          'Profil indisponible : vérifie ta connexion.');
    }
  }

  /// Profil de la personne connectée, ou `null` si elle n'a pas encore de pseudo.
  Future<PublicProfile?> myProfile() async {
    final id = userId;
    return id == null ? null : profileById(id);
  }

  /// Vrai si personne n'utilise ce pseudo.
  Future<bool> isPseudoAvailable(String pseudo) =>
      _client.isPseudoAvailable(pseudo);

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
      final problem = PhotoStorage.problem(newPhoto);
      if (problem != null) throw SocialException(problem);
      try {
        uploaded = await _photos.upload(newPhoto, subfolder: 'profil/');
      } catch (error, stack) {
        appLog.w('Photo de profil non envoyée',
            error: error, stackTrace: stack);
        throw const SocialException(
            'Envoi de la photo impossible : vérifie ta connexion.');
      }
      photo = uploaded;
    }

    try {
      await _client.rpc<dynamic>('definir_profil', params: {
        'p_pseudo': pseudo.trim(),
        'p_bio': bio.trim(),
        'p_photo': photo,
      });
    } on PostgrestException catch (error, stack) {
      appLog.w('Profil public refusé par la base',
          error: error, stackTrace: stack);
      if (uploaded != null) await _photos.removeQuietly(uploaded);
      // Les messages de definir_profil sont écrits pour être affichés.
      throw SocialException(error.message);
    } catch (error, stack) {
      appLog.w('Profil public non enregistré', error: error, stackTrace: stack);
      if (uploaded != null) await _photos.removeQuietly(uploaded);
      throw const SocialException(
          'Enregistrement impossible : vérifie ta connexion.');
    }

    // L'ancienne photo ne sert plus.
    if (currentPhoto != null &&
        currentPhoto != photo &&
        currentPhoto.startsWith('utilisateurs/$id/profil/')) {
      await _photos.removeQuietly(currentPhoto);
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
    } on PostgrestException catch (error, stack) {
      // Déjà abonné : la demande est satisfaite, ce n'est pas une erreur.
      if (error.code == '23505') return;
      appLog.w('Abonnement refusé par la base',
          error: error, stackTrace: stack);
      throw const SocialException('Abonnement impossible pour le moment.');
    } catch (error, stack) {
      appLog.w('Abonnement non enregistré', error: error, stackTrace: stack);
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
    } catch (error, stack) {
      appLog.w('Désabonnement non enregistré', error: error, stackTrace: stack);
      throw const SocialException(
          'Désabonnement impossible : vérifie ta connexion.');
    }
  }

  /// Identifiants des comptes que [id] suit (sans les profils). Lus par
  /// pages : Supabase ne renvoie jamais plus de [supabaseMaxRows] lignes.
  Future<Set<String>> followingIds(String id) async {
    try {
      final ids = <String>{};
      for (var offset = 0;; offset += supabaseMaxRows) {
        final rows = await _client
            .from('abonnements')
            .select('suivi_id')
            .eq('abonne_id', id)
            .order('suivi_id', ascending: true)
            .range(offset, offset + supabaseMaxRows - 1);
        ids.addAll([for (final row in rows) '${row['suivi_id']}']);
        if (rows.length < supabaseMaxRows) return ids;
      }
    } catch (error, stack) {
      appLog.w('Abonnements non lus', error: error, stackTrace: stack);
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
    } catch (error, stack) {
      appLog.w('Liste de profils non lue', error: error, stackTrace: stack);
      throw const SocialException('Liste indisponible : vérifie ta connexion.');
    }
  }

  PhotoStorage get _photos => PhotoStorage(_client);
}
