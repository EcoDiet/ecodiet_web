/// Adresse et clé publique du projet Supabase, seule source de données de
/// l'app. Elles sont passées à la compilation :
/// `--dart-define=SUPABASE_URL=… --dart-define=SUPABASE_ANON_KEY=…`.
class SupabaseSettings {
  const SupabaseSettings._(this.url, this.anonKey);

  final String url;

  /// Clé publique (`sb_publishable_…`), jamais la clé secrète.
  final String anonKey;

  /// `null` s'il manque l'adresse ou la clé.
  static SupabaseSettings? from(
      {required String url, required String anonKey}) {
    final u = url.trim();
    final k = anonKey.trim();
    if (u.isEmpty || k.isEmpty) return null;
    return SupabaseSettings._(u, k);
  }

  /// Valeurs reçues à la compilation, `null` s'il en manque une.
  static SupabaseSettings? get compiled => from(
        url: const String.fromEnvironment('SUPABASE_URL'),
        anonKey: const String.fromEnvironment('SUPABASE_ANON_KEY'),
      );
}
