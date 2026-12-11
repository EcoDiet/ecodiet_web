import 'package:eco_diet_v0/services/supabase_settings.dart';
import 'package:flutter_test/flutter_test.dart';

// Supabase est la seule source de données : l'app n'a besoin que de son
// adresse et de sa clé publique, sans réglage DATA_PROVIDER à côté.
void main() {
  test('adresse et clé suffisent, espaces retirés', () {
    final settings = SupabaseSettings.from(
        url: ' https://projet.supabase.co ', anonKey: ' sb_publishable_x\n');
    expect(settings?.url, 'https://projet.supabase.co');
    expect(settings?.anonKey, 'sb_publishable_x');
  });

  test('il manque l\'une des deux : pas de réglages', () {
    expect(SupabaseSettings.from(url: '', anonKey: 'sb_publishable_x'), isNull);
    expect(
        SupabaseSettings.from(url: 'https://projet.supabase.co', anonKey: '  '),
        isNull);
  });

  test('sans --dart-define dans les tests : pas de réglages', () {
    expect(SupabaseSettings.compiled, isNull);
  });
}
