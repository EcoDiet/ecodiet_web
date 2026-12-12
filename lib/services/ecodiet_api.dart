import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;
import 'favorites_service.dart';
import 'goal_fit.dart';
import 'recipe_publisher.dart';
import 'review_service.dart';
import 'social_service.dart';
import 'supabase_account.dart';
import 'supabase_catalog.dart';
import '../models/recette.dart';
import '../models/taste_profile.dart';
import '../models/quiz.dart';
import '../models/user.dart' as app_models;
import '../models/user.dart' hide User;
import '../utils/app_log.dart';

part 'api/catalog_api.dart';
part 'api/library_api.dart';
part 'api/quiz_api.dart';
part 'api/session_api.dart';
part 'api/taste_api.dart';

const String kMarmitonImageBaseUrl = 'https://assets.afcdn.com/recipe/';

/// Adresse de base des photos de recettes : le bucket `recettes` de Supabase
/// (voir [EcoDietApi.configureSupabase]) ; vide sans Supabase.
String recetteImageBaseUrl = '';

/// Journal des erreurs récupérées (fallbacks) : visible en debug uniquement.

/// Trace une erreur volontairement absorbée. `expected` : fallback normal
/// (ex. tentative de décodage), journalisé au niveau trace.
void _logIgnored(
  String where,
  Object error,
  StackTrace stack, {
  bool expected = false,
}) {
  final message = '$where: erreur ignoree';
  if (expected) {
    appLog.t(message, error: error, stackTrace: stack);
  } else {
    appLog.w(message, error: error, stackTrace: stack);
  }
}

/// Retourne l'URL complète d'une image recette à partir du nom de fichier stocké en BDD.
String recetteImageUrl(String photo) {
  if (photo.isEmpty) return '';
  if (photo.startsWith('http')) return photo;
  if (photo.toLowerCase().endsWith('.jpg') ||
      photo.toLowerCase().endsWith('.jpeg') ||
      photo.toLowerCase().endsWith('.png') ||
      photo.toLowerCase().endsWith('.webp')) {
    if (recetteImageBaseUrl.isEmpty) return '';
    return '$recetteImageBaseUrl$photo';
  }
  return '$kMarmitonImageBaseUrl$photo';
}

/// Service API principal pour EcoDiet
/// Centralise toutes les opérations entre le front-end et la base de données
class EcoDietApi extends _ApiCore
    with _SessionApi, _CatalogApi, _LibraryApi, _TasteApi, _QuizApi {
  static final EcoDietApi _instance = EcoDietApi._internal();

  factory EcoDietApi() => _instance;
  EcoDietApi._internal();

  @override
  void _clearCaches() {
    _catalogCache = null;
    _catalogCacheAt = null;
    _recetteCompleteCache.clear();
    _recetteCompleteCacheAt.clear();
  }
}

/// État partagé par les parties de [EcoDietApi] (configuration, compte
/// connecté, caches). Chaque domaine est dans `api/`.
abstract class _ApiCore {
  // Session utilisateur courante
  app_models.User? _currentUser;
  // Catalogue lu dans Supabase. Null : Supabase n'est pas configuré.
  SupabaseCatalog? _supabaseCatalog;
  // Comptes et données du compte dans Supabase. Null : pas de comptes.
  SupabaseAccount? _supabaseAccount;
  bool _lastSignupNeedsEmailConfirmation = false;
  static const Duration _cacheTtl = Duration(minutes: 5);
  final Map<String, RecetteComplete> _recetteCompleteCache = {};
  final Map<String, DateTime> _recetteCompleteCacheAt = {};
  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  bool _localStateLoaded = false;
  Set<String> _localFavoriteIds = <String>{};
  Map<int, Set<String>> _localFolderRecipes = <int, Set<String>>{};
  List<Map<String, dynamic>> _localFolders = <Map<String, dynamic>>[];
  int _localNextFolderId = 1;

  /// Lit le catalogue (accueil, fiches recettes) et ses photos dans Supabase,
  /// et, avec [accountClient], y gère aussi les comptes et leurs données
  /// (favoris, dossiers, préférences, nom, goûts, scores de quiz). Sans
  /// adresse ou sans clé : ni catalogue, ni comptes.
  void configureSupabase({
    required String url,
    required String anonKey,
    http.Client? client,
    SupabaseClient? accountClient,
  }) {
    final enabled = url.trim().isNotEmpty && anonKey.trim().isNotEmpty;
    _supabaseCatalog = enabled
        ? SupabaseCatalog(url: url, anonKey: anonKey, client: client)
        : null;
    _supabaseAccount = enabled && accountClient != null
        ? SupabaseAccount(accountClient)
        : null;
    _recipePublisher = enabled && accountClient != null
        ? RecipePublisher(accountClient)
        : null;
    _social =
        enabled && accountClient != null ? SocialService(accountClient) : null;
    _reviews =
        enabled && accountClient != null ? ReviewService(accountClient) : null;
    recetteImageBaseUrl = _supabaseCatalog?.imageBaseUrl ?? '';
    _clearCaches();
  }

  /// Vrai si le catalogue est lu dans Supabase.
  bool get usesSupabaseCatalog => _supabaseCatalog != null;

  RecipePublisher? _recipePublisher;

  /// Publication de recettes, si les comptes sont dans Supabase et qu'une
  /// personne est connectée ; `null` sinon.
  RecipePublisher? get recipePublisher =>
      _supabaseAccount?.userId == null ? null : _recipePublisher;

  SocialService? _social;

  /// Profils publics et abonnements, si les comptes sont dans Supabase et
  /// qu'une personne est connectée ; `null` sinon.
  SocialService? get social =>
      _supabaseAccount?.userId == null ? null : _social;

  ReviewService? _reviews;

  /// Notes et commentaires, si le catalogue est dans Supabase (lecture sans
  /// compte ; écrire demande une personne connectée) ; `null` sinon.
  ReviewService? get reviews => _reviews;

  /// Identifiant Supabase de la personne connectée, ou `null`.
  String? get supabaseUserId => _supabaseAccount?.userId;

  /// Vrai si les comptes sont gérés par Supabase Auth.
  bool get usesSupabaseAccounts => _supabaseAccount != null;

  /// Vrai si l'app peut envoyer un lien « mot de passe oublié ».
  bool get canResetPassword => usesSupabaseAccounts;

  /// Vrai si la dernière inscription attend la confirmation de l'e-mail.
  bool get lastSignupNeedsEmailConfirmation =>
      _lastSignupNeedsEmailConfirmation;

  /// Adresse de l'app, sans route : les liens des e-mails y ramènent.
  String? get _appRedirectUrl {
    final base = Uri.base;
    if (!base.isScheme('http') && !base.isScheme('https')) return null;
    return '${base.origin}${base.path}';
  }

  /// Vide les caches de tous les domaines (implémenté dans [EcoDietApi]).
  void _clearCaches();

  bool _isCacheValid(DateTime? at) {
    if (at == null) return false;
    return DateTime.now().difference(at) < _cacheTtl;
  }

  /// Dernier document échangé avec le serveur : évite les envois inutiles
  /// (une simple lecture réenregistre l'état local).
  String? _lastSyncedState;

  int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse('$value') ?? 0;
  }

  // Fonctions d'un domaine utilisées par un autre (implémentées dans api/).
  Future<void> _saveSession(app_models.User user);
  Future<bool> _updateSupabaseProfile(Map<String, dynamic> values);
  String _storageKey(String suffix, {String? userId});
  Future<void> _pullServerState();
  bool get _preferencesMigrationPending;
  void _forgetLegacyState();
  Future<void> _keepPreferences(String? userId, UserPreferences preferences);
  void _resetLocalStateCache();
  Future<List<RecettePreview>> _recettesByIds(Set<String> ids);
}

/// Classe représentant le résultat d'une opération API
class ApiResult<T> {
  final T? data;
  final String? error;
  final bool isSuccess;

  ApiResult._({this.data, this.error, required this.isSuccess});

  factory ApiResult.success(T data) => ApiResult._(data: data, isSuccess: true);
  factory ApiResult.error(String error) =>
      ApiResult._(error: error, isSuccess: false);
}
