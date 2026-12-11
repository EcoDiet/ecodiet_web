import 'package:supabase_flutter/supabase_flutter.dart';

/// Règles communes aux services qui parlent à Supabase.
extension EcoDietSupabaseClient on SupabaseClient {
  /// Identifiant de la personne connectée, ou `null` sans session.
  String? get signedInUserId =>
      auth.currentSession == null ? null : auth.currentUser?.id;

  /// Vrai si personne n'utilise ce pseudo (fonction `pseudo_disponible`).
  /// En cas de doute, vrai : la base refuse de toute façon un pseudo en
  /// double.
  Future<bool> isPseudoAvailable(String pseudo) async =>
      await rpc<dynamic>('pseudo_disponible', params: {'p_pseudo': pseudo}) !=
      false;
}
