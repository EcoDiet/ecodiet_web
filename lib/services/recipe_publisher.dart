import 'dart:math';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Échec d'une publication, avec un message prêt à afficher.
class PublishException implements Exception {
  const PublishException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Recette prête à publier, telle que le formulaire la remplit.
class RecipeDraft {
  const RecipeDraft({
    required this.titre,
    required this.photo,
    required this.dureeMinute,
    required this.typePlatId,
    required this.regimeId,
    required this.ingredients,
    required this.etapes,
    required this.portions,
    this.allergenes = const [],
    this.occasions = const [],
  });

  final String titre;

  /// Photo déjà réduite par le sélecteur (1 600 px de côté au plus).
  final Uint8List photo;
  final int dureeMinute;
  final int typePlatId;
  final int regimeId;

  /// Lignes complètes : « 200 g de farine ».
  final List<String> ingredients;
  final List<String> etapes;

  /// Nombre de portions, de 1 à 50.
  final int portions;
  final List<int> allergenes;
  final List<int> occasions;
}

/// Publication et suppression des recettes des utilisateurs.
///
/// La photo part dans le bucket `recettes`, sous `utilisateurs/<id du compte>/`,
/// seul dossier où la base laisse écrire ce compte. La recette passe ensuite
/// par la fonction `publier_recette`, qui vérifie chaque champ : l'app n'écrit
/// jamais directement dans le catalogue.
class RecipePublisher {
  RecipePublisher(this._client);

  final SupabaseClient _client;

  static const bucket = 'recettes';

  /// Même limite que le bucket (migration 20261209170000).
  static const maxPhotoBytes = 5 * 1024 * 1024;

  String? get _userId =>
      _client.auth.currentSession == null ? null : _client.auth.currentUser?.id;

  /// Type d'image d'après ses premiers octets, ou `null` si ce n'est ni du
  /// JPEG, ni du PNG, ni du WebP. Plus fiable que l'extension ou le type
  /// annoncé par le navigateur.
  static String? imageContentType(Uint8List bytes) {
    bool at(int offset, List<int> magic) {
      if (bytes.length < offset + magic.length) return false;
      for (var i = 0; i < magic.length; i++) {
        if (bytes[offset + i] != magic[i]) return false;
      }
      return true;
    }

    if (at(0, const [0xFF, 0xD8, 0xFF])) return 'image/jpeg';
    if (at(0, const [0x89, 0x50, 0x4E, 0x47])) return 'image/png';
    if (at(0, const [0x52, 0x49, 0x46, 0x46]) &&
        at(8, const [0x57, 0x45, 0x42, 0x50])) {
      return 'image/webp';
    }
    return null;
  }

  static const imageExtensions = {
    'image/jpeg': 'jpg',
    'image/png': 'png',
    'image/webp': 'webp',
  };

  /// Nom de fichier imprévisible : 32 caractères hexadécimaux.
  static String randomFileName() {
    final random = Random.secure();
    return List.generate(16, (_) => random.nextInt(256))
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
  }

  /// Publie la recette et renvoie son identifiant.
  Future<String> publish(RecipeDraft draft) async {
    final userId = _userId;
    if (userId == null) {
      throw const PublishException('Connecte-toi pour publier une recette.');
    }
    final type = imageContentType(draft.photo);
    if (type == null) {
      throw const PublishException(
          'Format de photo non pris en charge : choisis une photo JPEG, PNG ou WebP.');
    }
    if (draft.photo.length > maxPhotoBytes) {
      throw const PublishException('Photo trop lourde : 5 Mo au plus.');
    }

    final path = 'utilisateurs/$userId/${randomFileName()}.${imageExtensions[type]}';
    try {
      await _client.storage.from(bucket).uploadBinary(
            path,
            draft.photo,
            fileOptions: FileOptions(contentType: type, cacheControl: '2592000'),
          );
    } on StorageException catch (e) {
      throw PublishException('Envoi de la photo impossible (${e.message}).');
    } catch (_) {
      throw const PublishException(
          'Envoi de la photo impossible : vérifie ta connexion.');
    }

    try {
      final id = await _client.rpc('publier_recette', params: {
        'p_titre': draft.titre,
        'p_photo': path,
        'p_duree_minute': draft.dureeMinute,
        'p_type_plat_id': draft.typePlatId,
        'p_regime_id': draft.regimeId,
        'p_ingredients': draft.ingredients,
        'p_etapes': draft.etapes,
        'p_allergenes': draft.allergenes,
        'p_occasions': draft.occasions,
        'p_portions': draft.portions,
      });
      return id as String;
    } on PostgrestException catch (e) {
      await _removeQuietly(path);
      // Les messages de publier_recette sont écrits pour être affichés.
      throw PublishException(e.message);
    } catch (_) {
      await _removeQuietly(path);
      throw const PublishException(
          'Publication impossible : vérifie ta connexion.');
    }
  }

  /// Supprime une de ses recettes, puis sa photo.
  Future<void> delete({required String recetteId, required String photo}) async {
    final userId = _userId;
    if (userId == null) {
      throw const PublishException('Connecte-toi pour supprimer une recette.');
    }
    try {
      await _client.rpc('supprimer_recette', params: {'p_recette_id': recetteId});
    } on PostgrestException catch (e) {
      throw PublishException(e.message);
    } catch (_) {
      throw const PublishException(
          'Suppression impossible : vérifie ta connexion.');
    }
    if (photo.startsWith('utilisateurs/$userId/')) await _removeQuietly(photo);
  }

  /// Une photo restée sans recette ne gêne pas : on n'interrompt rien pour elle.
  Future<void> _removeQuietly(String path) async {
    try {
      await _client.storage.from(bucket).remove([path]);
    } catch (_) {}
  }
}
