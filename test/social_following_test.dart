import 'dart:convert';

import 'package:eco_diet_v0/services/social_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthClientOptions, SupabaseClient;

// Le fil lit la liste des comptes suivis : Supabase n'en renvoie jamais plus
// de 1000 par réponse (max_rows), la liste doit donc être lue par pages.
void main() {
  test('plus de 1000 abonnements : tous lus', () async {
    final followed = [
      for (var i = 0; i < 1500; i++) 'u${'$i'.padLeft(4, '0')}'
    ];
    final client = SupabaseClient(
      'https://projet.supabase.test',
      'cle-publique',
      httpClient: MockClient((request) async {
        final q = request.url.queryParameters;
        expect(request.url.path, '/rest/v1/abonnements');
        expect(q['abonne_id'], 'eq.moi');
        final offset = int.tryParse(q['offset'] ?? '') ?? 0;
        final limit = int.tryParse(q['limit'] ?? '') ?? followed.length;
        // Comme Supabase : jamais plus de 1000 lignes.
        final page = followed
            .skip(offset)
            .take(limit < 1000 ? limit : 1000)
            .map((id) => {'suivi_id': id})
            .toList();
        return http.Response.bytes(utf8.encode(jsonEncode(page)), 200,
            headers: {'content-type': 'application/json; charset=utf-8'},
            request: request);
      }),
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    addTearDown(client.dispose);

    final ids = await SocialService(client).followingIds('moi');

    expect(ids, hasLength(1500));
    expect(ids, containsAll(['u0000', 'u0999', 'u1000', 'u1499']));
  });
}
