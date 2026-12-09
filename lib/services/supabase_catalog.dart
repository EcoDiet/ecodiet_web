import 'dart:convert';

import 'package:http/http.dart' as http;

/// Lecture du catalogue de recettes dans Supabase, par son API REST publique.
///
/// Le catalogue est public : la clé publique (`anon` ou `publishable`) suffit,
/// sans connexion. Les deux vues lues renvoient le même format que les routes
/// `/catalog/previews` et `/catalog/recettes/:id` de `server/auth`, ce qui
/// permet à [EcoDietApi] de réutiliser sa lecture existante.
class SupabaseCatalog {
  SupabaseCatalog({
    required String url,
    required String anonKey,
    http.Client? client,
  })  : _baseUrl = url.trim().replaceAll(RegExp(r'/+$'), ''),
        _anonKey = anonKey.trim(),
        _http = client ?? http.Client();

  final String _baseUrl;
  final String _anonKey;
  final http.Client _http;

  /// Adresse de base des photos : le bucket public `recettes`.
  String get imageBaseUrl => '$_baseUrl/storage/v1/object/public/recettes/';

  /// Une ligne par recette (vue `v_recette_preview`). `null` si indisponible.
  Future<List<Map<String, dynamic>>?> previewRows() =>
      _select('v_recette_preview', {'select': '*', 'order': 'recette_id'});

  /// Fiche complète d'une recette (vue `v_recette_complete`), ou `null` si
  /// elle n'existe pas ou si Supabase ne répond pas.
  Future<Map<String, dynamic>?> recetteRow(String recetteId) async {
    final rows = await _select('v_recette_complete', {
      'select': '*',
      'recette_id': 'eq.$recetteId',
      'limit': '1',
    });
    return (rows == null || rows.isEmpty) ? null : rows.first;
  }

  /// Tous les quiz, du plus ancien au plus récent. `null` si indisponible.
  Future<List<Map<String, dynamic>>?> quizRows() =>
      _select('quiz', {'select': '*', 'order': 'quiz_id'});

  /// Un quiz, ou `null` s'il n'existe pas ou si Supabase ne répond pas.
  Future<Map<String, dynamic>?> quizRow(int quizId) async {
    final rows = await _select('quiz', {
      'select': '*',
      'quiz_id': 'eq.$quizId',
      'limit': '1',
    });
    return (rows == null || rows.isEmpty) ? null : rows.first;
  }

  /// Questions d'un quiz dans l'ordre, chacune avec ses réponses
  /// (`quiz_option`), en une seule requête. `null` si indisponible.
  Future<List<Map<String, dynamic>>?> quizQuestionRows(int quizId) =>
      _select('quiz_question', {
        'select': '*,quiz_option(*)',
        'quiz_id': 'eq.$quizId',
        'order': 'order_index',
        'quiz_option.order': 'order_index',
      });

  Future<List<Map<String, dynamic>>?> _select(
    String view,
    Map<String, String> query,
  ) async {
    final uri = Uri.parse('$_baseUrl/rest/v1/$view')
        .replace(queryParameters: query);
    final response = await _http.get(uri, headers: {
      'apikey': _anonKey,
      'Accept': 'application/json',
    });
    if (response.statusCode != 200) return null;
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! List) return null;
    return [
      for (final row in decoded.whereType<Map>()) Map<String, dynamic>.from(row),
    ];
  }
}
