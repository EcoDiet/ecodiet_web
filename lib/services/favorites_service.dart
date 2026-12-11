import 'package:flutter/foundation.dart';

import 'ecodiet_api.dart';

/// Favoris affichés : identifiants des recettes, la seule source lue par les
/// écrans (cœurs, liste des favoris). Remplie depuis l'API ([replaceAll],
/// [ensureLoaded]) ; [setFavorite] est le seul geste « ajouter ou retirer ».
class FavoritesService extends ChangeNotifier {
  static final FavoritesService _instance = FavoritesService._internal();
  factory FavoritesService() => _instance;
  FavoritesService._internal();

  final Set<String> _ids = {};

  /// Vrai une fois les favoris du compte lus ; remis à faux par [clear].
  bool _loaded = false;

  Set<String> get ids => Set.unmodifiable(_ids);
  int get count => _ids.length;

  bool isFavorite(String id) => _ids.contains(id);

  /// Remplace l'affichage par les favoris du compte.
  void replaceAll(Iterable<String> ids) {
    _ids
      ..clear()
      ..addAll(ids);
    _loaded = true;
    notifyListeners();
  }

  /// Lit les favoris du compte s'ils ne l'ont pas encore été (page ouverte
  /// directement, avant l'accueil).
  Future<void> ensureLoaded(EcoDietApi api) async {
    if (_loaded) return;
    replaceAll(await api.getFavoriteIds());
  }

  /// Déconnexion : plus rien d'affiché, relu au prochain besoin.
  void clear() {
    _ids.clear();
    _loaded = false;
    notifyListeners();
  }

  void _set(String id, bool favorite) {
    final changed = favorite ? _ids.add(id) : _ids.remove(id);
    if (changed) notifyListeners();
  }

  /// Ajoute ou retire un favori : l'écran change tout de suite, puis l'API
  /// l'enregistre (appareil et compte). Si l'envoi échoue, l'écran revient à
  /// l'état d'avant et `false` est renvoyé, pour que l'appelant le signale.
  /// Sans session, rien ne change : un favori n'est gardé nulle part hors
  /// compte.
  Future<bool> setFavorite(String id, bool favorite, EcoDietApi api) async {
    if (!api.isLoggedIn) return false;
    final before = isFavorite(id);
    _set(id, favorite);
    final saved = await api.toggleFavorite(id, favorite: favorite);
    if (!saved) _set(id, before);
    return saved;
  }

  /// Ajoute plusieurs favoris (coups de cœur du swipe). Retourne ceux que
  /// l'API n'a pas enregistrés.
  Future<Set<String>> addFavorites(Iterable<String> ids, EcoDietApi api) async {
    final failed = <String>{};
    for (final id in ids) {
      if (isFavorite(id)) continue;
      if (!await setFavorite(id, true, api)) failed.add(id);
    }
    return failed;
  }
}
