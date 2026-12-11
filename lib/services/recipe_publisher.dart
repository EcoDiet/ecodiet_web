import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../utils/app_log.dart';
import 'photo_storage.dart';
import 'supabase_client_x.dart';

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
/// La photo part par [PhotoStorage], dans `utilisateurs/<id du compte>/`.
/// La recette passe ensuite
/// par la fonction `publier_recette`, qui vérifie chaque champ : l'app n'écrit
/// jamais directement dans le catalogue.
class RecipePublisher {
  RecipePublisher(this._client);

  final SupabaseClient _client;

  PhotoStorage get _photos => PhotoStorage(_client);

  /// Publie la recette et renvoie son identifiant.
  Future<String> publish(RecipeDraft draft) async {
    if (_client.signedInUserId == null) {
      throw const PublishException('Connecte-toi pour publier une recette.');
    }
    final problem = PhotoStorage.problem(draft.photo);
    if (problem != null) throw PublishException(problem);

    final String path;
    try {
      path = await _photos.upload(draft.photo);
    } on StorageException catch (error, stack) {
      appLog.w('Photo de recette refusée', error: error, stackTrace: stack);
      throw PublishException(
          'Envoi de la photo impossible (${error.message}).');
    } catch (error, stack) {
      appLog.w('Photo de recette non envoyée', error: error, stackTrace: stack);
      throw const PublishException(
          'Envoi de la photo impossible : vérifie ta connexion.');
    }

    try {
      final id = await _client.rpc<dynamic>('publier_recette', params: {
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
    } on PostgrestException catch (error, stack) {
      appLog.w('Publication refusée par la base',
          error: error, stackTrace: stack);
      await _photos.removeQuietly(path);
      // Les messages de publier_recette sont écrits pour être affichés.
      throw PublishException(error.message);
    } catch (error, stack) {
      appLog.w('Publication sans réponse', error: error, stackTrace: stack);
      await _photos.removeQuietly(path);
      throw const PublishException(
          'Publication impossible : vérifie ta connexion.');
    }
  }

  /// Supprime une de ses recettes, puis sa photo.
  Future<void> delete(
      {required String recetteId, required String photo}) async {
    final userId = _client.signedInUserId;
    if (userId == null) {
      throw const PublishException('Connecte-toi pour supprimer une recette.');
    }
    try {
      await _client.rpc<dynamic>('supprimer_recette',
          params: {'p_recette_id': recetteId});
    } on PostgrestException catch (error, stack) {
      appLog.w('Suppression refusée par la base',
          error: error, stackTrace: stack);
      throw PublishException(error.message);
    } catch (error, stack) {
      appLog.w('Suppression sans réponse', error: error, stackTrace: stack);
      throw const PublishException(
          'Suppression impossible : vérifie ta connexion.');
    }
    if (photo.startsWith('utilisateurs/$userId/')) {
      await _photos.removeQuietly(photo);
    }
  }
}
