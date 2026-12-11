import 'dart:convert';

import 'package:http/http.dart' as http;

import '../utils/app_log.dart';

/// Lecture du catalogue de recettes dans Supabase, par son API REST publique.
///
/// Le catalogue est public : la clé publique (`anon` ou `publishable`) suffit,
/// sans connexion. [EcoDietApi] convertit les lignes des deux vues
/// (`v_recette_preview`, `v_recette_complete`) en modèles de l'app.
/// Lignes renvoyées au plus par réponse de Supabase (`max_rows` du projet,
/// voir `supabase/config.jsonc`). Une lecture par pages doit en demander
/// autant : moins de lignes reçues veut dire « fin de la liste ».
const supabaseMaxRows = 1000;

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

  /// Une ligne par recette (vue `v_recette_preview`), lue par pages : tout
  /// le catalogue, ou `null` si une page manque.
  Future<List<Map<String, dynamic>>?> previewRows() =>
      _selectAll('v_recette_preview', {'select': '*', 'order': 'recette_id'});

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

  /// Toutes les lignes, page après page : Supabase n'en renvoie jamais plus
  /// de [supabaseMaxRows] par réponse, et coupe sans prévenir. [query] doit
  /// avoir un ordre stable (`order`). `null` si une page est indisponible :
  /// mieux vaut le message d'erreur de l'app qu'une liste coupée.
  Future<List<Map<String, dynamic>>?> _selectAll(
    String view,
    Map<String, String> query,
  ) async {
    final all = <Map<String, dynamic>>[];
    while (true) {
      final page = await _select(view, {
        ...query,
        'limit': '$supabaseMaxRows',
        'offset': '${all.length}',
      });
      if (page == null) return null;
      all.addAll(page);
      if (page.length < supabaseMaxRows) return all;
    }
  }

  Future<List<Map<String, dynamic>>?> _select(
    String view,
    Map<String, String> query,
  ) async {
    final uri =
        Uri.parse('$_baseUrl/rest/v1/$view').replace(queryParameters: query);
    final response = await _http.get(uri, headers: {
      'apikey': _anonKey,
      'Accept': 'application/json',
    });
    if (response.statusCode != 200) {
      appLog.w('Catalogue : $view illisible (statut ${response.statusCode})');
      return null;
    }
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! List) return null;
    return [
      for (final row in decoded.whereType<Map<dynamic, dynamic>>())
        Map<String, dynamic>.from(row),
    ];
  }
}
