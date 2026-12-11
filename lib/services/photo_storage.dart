import 'dart:math';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../utils/app_log.dart';
import 'supabase_client_x.dart';

/// Photos envoyées par les membres (recettes publiées, photo de profil) :
/// bucket public `recettes`, sous `utilisateurs/<id du compte>/`, seul
/// dossier où la base laisse écrire ce compte. Une seule règle pour le
/// format, le poids, le nom du fichier et l'envoi ; chaque appelant garde
/// ses messages d'erreur.
class PhotoStorage {
  PhotoStorage(this._client);

  final SupabaseClient _client;

  static const bucket = 'recettes';

  /// Même limite que le bucket (migration 20261209170000).
  static const maxPhotoBytes = 5 * 1024 * 1024;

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

  static const _extensions = {
    'image/jpeg': 'jpg',
    'image/png': 'png',
    'image/webp': 'webp',
  };

  /// Message prêt à afficher si la photo est refusée (format, poids),
  /// `null` si elle convient.
  static String? problem(Uint8List bytes) {
    if (imageContentType(bytes) == null) {
      return 'Format de photo non pris en charge : choisis une photo JPEG, '
          'PNG ou WebP.';
    }
    if (bytes.length > maxPhotoBytes) {
      return 'Photo trop lourde : 5 Mo au plus.';
    }
    return null;
  }

  /// Nom de fichier imprévisible : 32 caractères hexadécimaux.
  static String _randomFileName() {
    final random = Random.secure();
    return List.generate(16, (_) => random.nextInt(256))
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
  }

  /// Envoie une photo acceptée par [problem] dans le dossier du compte
  /// connecté (`utilisateurs/<id>/`, suivi de [subfolder]) et renvoie son
  /// chemin. Les erreurs de l'envoi remontent telles quelles.
  Future<String> upload(Uint8List bytes, {String subfolder = ''}) async {
    final type = imageContentType(bytes)!;
    final path = 'utilisateurs/${_client.signedInUserId}/$subfolder'
        '${_randomFileName()}.${_extensions[type]}';
    await _client.storage.from(bucket).uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: type, cacheControl: '2592000'),
        );
    return path;
  }

  /// Une photo restée sans recette ni profil ne gêne pas : on n'interrompt
  /// rien pour elle.
  Future<void> removeQuietly(String path) async {
    try {
      await _client.storage.from(bucket).remove([path]);
    } catch (error, stack) {
      appLog.w('Photo non retirée du stockage',
          error: error, stackTrace: stack);
    }
  }
}
